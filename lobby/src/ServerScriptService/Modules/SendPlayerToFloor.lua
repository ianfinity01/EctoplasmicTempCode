--!strict
-- SERVICES
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DatastoreService = game:GetService("DataStoreService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local TeleportService = game:GetService("TeleportService")

-- CONSTANTS
local FloorServerMemoryStore = MemoryStoreService:GetHashMap("FloorServerMemoryStore")
local ServerMemoryStore = MemoryStoreService:GetHashMap("ServerMemoryStore")
local FLOOR_INFO_EXPIRE = 24 * 60 * 60 -- 1 day

-- MODULES
local Places = require(ReplicatedStorage.Data.Places)

-- CLASSES
local Quota = require(ServerScriptService.Classes.Util.Quota)

-- KNIT SERVICES
local QuotaService = require(ServerScriptService.Services.QuotaService)
local RegionService = require(ServerScriptService.Services.RegionService)

--[[
	Find the floor id from the PrivateServerId
	ServerMemoryStore -> [PrivateServerId] = FloorId
	
	Get data about a floor from its floor id
	FloorDatastore -> [FloorId] = FloorData
	
	Get PrivateServerId from FloorId
	FloorServerMemoryStore -> [FloorId] = {Id = PrivateServerId, AccessCode = PrivateServerAccessCode}
	
	Get FloorId and Room Number from userId
	PlayerAddressDatastore -> [UserId] = {[Region] = {FloorId = FloorId, Index = RoomNumber}}
	
	Find the next available room
	FreeRoomDatastore -> [Region] = RoomNumber (NumRoomsPerFloor*FloorNumber + (RoomNumber - 1))
]]

return function(player: Player | {Player}, memQuota: Quota.Class, floorId: string)
	if not memQuota then
		error("QUOTA MUST NOT BE NIL!")
	end
	
	local reservation
	
	local s, e = pcall(function()
		reservation = memQuota:Reserve(2)
	end)
	
	if not s then
		warn("Failed to reserve quota to send player to floor:\n"..e)
		return false, "Too many requests, please wait."
	end
	
	local code, privateServerId = nil, nil
	
	s, e = pcall(function()
		FloorServerMemoryStore:UpdateAsync(floorId, function(dat)
			if not dat or typeof(dat) ~= "table" or not dat.Id or not dat.AccessCode then
				code, privateServerId = TeleportService:ReserveServer(Places.Appartment)
				return {
					Id = privateServerId,
					AccessCode = code
				}
			end
			
			code = dat.AccessCode
			privateServerId = dat.Id
			
			return dat
		end, FLOOR_INFO_EXPIRE)
	end)
	
	memQuota:FulfillReservation(reservation, 1)
	
	if not s then
		memQuota:ForgiveReservation(reservation)
		warn("Failed to update access code for floor:\n"..e)
		return false, "Failed to update access code for floor."
	end
	
	s, e = pcall(function()
		ServerMemoryStore:SetAsync(privateServerId, floorId, FLOOR_INFO_EXPIRE)
	end)
	
	memQuota:FulfillReservation(reservation)
	
	if not s then
		warn("Failed to update server's floor id:\n"..e)
		return false, "Failed to update server's floor id."
	end
	
	s, e = pcall(function()
		TeleportService:TeleportToPrivateServer(Places.Appartment, code, typeof(player) == "table" and player or {player})
	end)
	
	if not s then
		warn("Failed to teleport player to floor:\n"..e)
		return false, "Failed to teleport player to floor."
	end
	
	return true, "Success."
end