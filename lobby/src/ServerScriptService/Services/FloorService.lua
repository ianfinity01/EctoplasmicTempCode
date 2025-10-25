--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local DatastoreService = game:GetService("DataStoreService")
local ServerScriptService = game:GetService("ServerScriptService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local MessagingService = game:GetService("MessagingService")
local QuotaService = require(ServerScriptService.Services.QuotaService)

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)
local FloorDataGenerator = require(ServerScriptService.Modules.FloorDataGenerator)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local PlayerRoom = require(ServerScriptService.Classes.Map.PlayerRoom)
local Quota = require(ServerScriptService.Classes.Util.Quota)

-- CONSTANTS
local ServerMemoryStore = MemoryStoreService:GetHashMap("ServerMemoryStore")
local FloorDatastore = DatastoreService:GetDataStore("FloorDatastore")
local FloorServerMemoryStore = MemoryStoreService:GetHashMap("FloorServerMemoryStore")
local StatusMemoryStore = MemoryStoreService:GetHashMap("StatusMemoryStore")
local ALWAYS_STUDIO_OVERRIDE = false
local PLAYER_STATUS_EXPIRE = 60*60*5 -- 5 hours
--[[
	Find the floor id from the PrivateServerId
	ServerDatastore -> [PrivateServerId] = FloorId
	
	Get data about a floor from its floor id
	FloorDatastore -> [FloorId] = FloorData
	
	Get PrivateServerId from FloorId
	FloorServerDatastore -> [FloorId] = {Id = PrivateServerId, AccessCode = PrivateServerAccessCode}
	
	Get FloorId and Room Number from userId
	PlayerAddressDatastore -> [UserId] = {[Region] = {FloorId = FloorId, Index = RoomNumber}}
	
	Find the next available room
	FreeRoomDatastore -> [Region] = RoomNumber (NumRoomsPerFloor*FloorNumber + (RoomNumber - 1)),
	
	Figure out a player's current floor number (nil if they're not at their appartment)
	StatusMemoryStore -> [UserId] = FloorId?
]]

-- INITIALIZATION
local closeReservation: Quota.Reservation? = nil

-- SERVICE DEF
local FloorService = {
	Name = "FloorService",
	Client = {

	},
	ServerShutdownMessage = nil :: string?,
	FloorId = nil :: string?,
	FloorDat = nil :: FloorDataGenerator.Data?,
	ResidentJoined = EventEmitter.new() :: EventEmitter.Class<Player>,
	ResidentLeft = EventEmitter.new() :: EventEmitter.Class<Player>,
	CloseReservation = nil :: Quota.Reservation?,
	CloseReservationMem = nil :: Quota.Reservation?,
	LeaveReservations = {} :: {[Player]: Quota.Reservation},
	Config = {
		TestingPrivateServerId = -1,
		TestingFloorId = "NA-1"
	}
}

-- TYPE DEF
export type Service = typeof(FloorService)

function FloorService.CheckPlayerAccess(self: Service, player: Player): boolean
	local access = PlayerRoom.GetPlayerAccessableRooms(player.UserId)

	if #access == 0 then -- make sure they have access to at least one room
		local NotificationService = require(ServerScriptService.Services.NotificationService)
		NotificationService:ShowLargeNotification(player, "No Access", "You do not have access to this floor. This could be because you are not a guest at any of the rooms, or the owner of the room you are a guest in left.")

		-- TODO: send them to their floor
		return false
	end
	
	return true
end

function FloorService.OnPlayerJoin(self: Service, player: Player)
	local access = self:CheckPlayerAccess(player)
	
	if not access then -- make sure they have access to this floor
		return
	end
	
	local index = self:GetPlayerRoomInd(player)
	
	if not index then -- check if they're not a resident	
		return
	end
	
	self.ResidentJoined:Emit(player)
	
	FloorDataGenerator.UpdatePlayer(self.FloorDat :: FloorDataGenerator.Data, index) -- update their LastOnline
	
	-- update the info so invites work
	task.spawn(function()
		local quota = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.MemoryStatus)
		local reservation
		
		local s, e = pcall(function()
			reservation = quota:Reserve(1)
		end)
		
		if not s then
			warn("Failed to update player status when getting quota:\n"..e)
			return
		end
		
		s, e = pcall(function()
			local leaveReservation = quota:Reserve(1)
			self.LeaveReservations[player] = leaveReservation
		end)
		
		if not s then
			warn("Failed to update player status when getting quota:\n"..e)
			quota:ForgiveReservation(reservation)
			return
		end
		
		s, e = pcall(function()
			StatusMemoryStore:SetAsync(player.UserId, self.FloorId, PLAYER_STATUS_EXPIRE)
		end)
		
		quota:FulfillReservation(reservation)
		
		if not s then
			warn("Failed to update player status memorystore:\n"..e)
			if self.LeaveReservations[player] then
				quota:ForgiveReservation(self.LeaveReservations[player])
				self.LeaveReservations[player] = nil
			end
			return
		end
	end)
end

function FloorService.OnPlayerLeave(self: Service, player: Player)
	task.spawn(function()
		local reservation = self.LeaveReservations[player]
		if not reservation then -- make sure that they have a status to clear
			return
		end
		
		self.LeaveReservations[player] = nil
		
		local quota = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.MemoryStatus)
		local s, e = pcall(function()
			StatusMemoryStore:RemoveAsync(player.UserId)
		end)
		
		quota:FulfillReservation(reservation)
		
		if not s then
			warn("Failed to clear player's status memorystore:\n"..e)
			return
		end
	end)
	
	local index = self:GetPlayerRoomInd(player)
	if not index then -- make sure they're a resident
		return
	end

	self.ResidentLeft:Emit(player)
end

function FloorService.GetResidentsInServer(self: Service): {Player}
	local residents = {}
	
	for _, player in Players:GetPlayers() do
		if not self:GetPlayerRoomInd(player) then
			continue
		end
		
		table.insert(residents, player)
	end
	
	return residents
end

--[[
Parameters: player (the player to get the room index of)
Returns: nubmer (their room index if they are a resident, nil if they are not a resident)
]]
function FloorService.GetPlayerRoomInd(self: Service, player: Player): number?
	return FloorDataGenerator.FindPlayerIndex(self.FloorDat :: FloorDataGenerator.Data, player.UserId)
end

function FloorService.AfterLoaded(self: Service)
	local RoomService = require(ServerScriptService.Services.RoomService)
	RoomService.PlayerAccessChanged:Connect(function(player: Player, room: PlayerRoom.Class, access: boolean)
		self:CheckPlayerAccess(player)
	end)
	
	for _, player in Players:GetPlayers() do
		self:OnPlayerJoin(player)
	end
	Players.PlayerAdded:Connect(function(player)
		self:OnPlayerJoin(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self:OnPlayerLeave(player)
	end)
end

function FloorService.Load(self: Service)
	local RoomService = require(ServerScriptService.Services.RoomService)
	FloorDataGenerator.ForEachPlayer(self.FloorDat :: FloorDataGenerator.Data, function(playerDat, roomNumber)
		RoomService:_onPlayerDataAddedToRoom(playerDat, roomNumber)
	end)
	
	self:AfterLoaded()
end

function FloorService.RetrieveData(self: Service)
	local privateServerId = (RunService:IsStudio() or ALWAYS_STUDIO_OVERRIDE) and self.Config.TestingPrivateServerId or game.PrivateServerId

	if not privateServerId then
		self:ShutdownServer("Err: invalid floor PrivateServerId")
		return
	end

	local setFloorStatusQuota = QuotaService:GetServerQuota(Enums.ServerQuota.SetFloorStatus)
	local getFloorStatusQuota = QuotaService:GetServerQuota(Enums.ServerQuota.GetFloorStatus)
	local memFloorQuota = QuotaService:GetServerQuota(Enums.ServerQuota.FloorMemory)

	local loadReservation
	local loadReservationMem
	local success, errorMessage = pcall(function()
		self.CloseReservation = setFloorStatusQuota:Reserve(1)
		self.CloseReservationMem = memFloorQuota:Reserve(2)
		loadReservation = getFloorStatusQuota:Reserve(1)
		loadReservationMem = memFloorQuota:Reserve(1)
	end)
	
	if not success then
		self:ShutdownServer("Err: failed to reserve appropriate datastore quota to load/save floor data")
		warn(errorMessage)
		return
	end

	if privateServerId == self.Config.TestingPrivateServerId then
		self.FloorId = self.Config.TestingFloorId
		
		-- fulfill instead of forgive to make it more accurate to what will happen outside of testing
		memFloorQuota:FulfillReservation(loadReservationMem)
	else
		success, errorMessage = pcall(function()
			self.FloorId = ServerMemoryStore:GetAsync(privateServerId)
		end)
		
		memFloorQuota:FulfillReservation(loadReservationMem)

		if not success then
			self:ShutdownServer("Err: roblox datastores are down; failed to retrieve floorId")
			warn(errorMessage)
			return
		end
	end

	if not self.FloorId then
		self:ShutdownServer("Err: FloorId could not be found from PrivateServerId")
		return
	end
	
	local rawDat
	success, errorMessage = pcall(function()
		rawDat = FloorDatastore:GetAsync(self.FloorId)
	end)
	
	getFloorStatusQuota:FulfillReservation(loadReservation)
	
	if not success then
		self:ShutdownServer("Err: roblox datastores are down; failed to retrieve floor info")
		warn(errorMessage)
		return
	end

	if not rawDat then
		self:ShutdownServer("Err: Floor data could not be found from FloorId")
		return
	end
	
	local floorDat = FloorDataGenerator.Parse(rawDat)
	self.FloorDat = floorDat
	
	task.spawn(function()
		MessagingService:SubscribeAsync(self.FloorId, function(data: {any}, sent)
			if data[1] == Enums.FloorMessageType.AddPlayer then
				FloorDataGenerator.AddPlayer(floorDat, data[2], data[3])
			end
		end)
	end)
	
	self:Load()
	
	game:BindToClose(function()
		self:OnClose()
	end)
end

function FloorService.GetPlayerIdFromRoomNumber(self: Service, roomNumber: number): number?
	if not self.FloorDat then
		return nil
	end
	
	local playerData = FloorDataGenerator.GetPlayerAtIndex(self.FloorDat, roomNumber)
	if not playerData then
		return nil
	end
	
	return playerData.UserId
end

function FloorService.OnClose(self: Service)
	local s, e = pcall(function()
		if not (game["Run Service"]:IsStudio() or ALWAYS_STUDIO_OVERRIDE) then
			FloorServerMemoryStore:RemoveAsync(self.FloorId)
			ServerMemoryStore:RemoveAsync(game.PrivateServerId)
		end
	end)
	if not s then
		warn("ERROR DURING SERVER CLOSE, UPDATING ServerDatastore:\n"..e)
	end
	
	if not self.FloorDat then
		return
	end
	FloorDataGenerator.ForEachPlayer(self.FloorDat, function(plrDat, ind)
		local plrId = FloorDataGenerator.GetPlayerId(plrDat)
		local room = PlayerRoom.GetPlayerIdRoom(plrId)
		
		if not room then
			return
		end
		
		FloorDataGenerator.SetGuests(plrDat, room.guests)
	end)
	FloorDatastore:SetAsync(self.FloorId, self.FloorDat)
	-- NOTE: DO NOT CONSUME CLOSE RESERVATION BECAUSE THERE IS NO POINT, SERVER WILL CLOSE BEFORE QUOTA IS RESTORED
end

function FloorService.KnitStart(self: Service)
	task.spawn(function()
		self:RetrieveData()
	end)
end

function FloorService.ShutdownServer(self: Service, msg: string)
	warn("SERVER IS SHUTTING DOWN:\n"..msg)
	self.ServerShutdownMessage = msg :: string?
	for _, player in Players:GetPlayers() do
		player:Kick(msg)
	end
end

-- Makes sure player data is saved on server shutdown
game:BindToClose(function()
	FloorService:ShutdownServer("Server closed by developer.")
	wait(5) -- allow for data to be processed
end)

Players.PlayerAdded:Connect(function(player)
	if FloorService.ServerShutdownMessage then
		player:Kick(FloorService.ServerShutdownMessage)
	end
end)

return FloorService