--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)
local FloorDataGenerator = require(ServerScriptService.Modules.FloorDataGenerator)

-- CLASSES
local Room = require(ReplicatedStorage.Classes.Map.Room)
local ClientPlayerRoom = require(ReplicatedStorage.Classes.Map.PlayerRoom)
local PlayerRoom = require(ServerScriptService.Classes.Map.PlayerRoom)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- KNIT SERVICES
local QuotaService = require(ServerScriptService.Services.QuotaService)

-- SERVICEDEF
local RoomService = {
	Name = "RoomService",
	Client = {
		RoomPlayerChanged = Knit.CreateSignal(),
		RoomAccessChanged = Knit.CreateSignal(),
		RoomChanged = Knit.CreateSignal()
	},
	Config = {
		OldPlantAge = 14, -- 2 weeks
		DeadPlantAge = 60 -- 2 months
	},
	PlayerAccessChanged = EventEmitter.new() :: EventEmitter.Class<Player, PlayerRoom.Class, boolean>
}

-- TYPEDEF
export type Service = typeof(RoomService)

function RoomService.RegisterModel(self: Service, room: ClientPlayerRoom.RoomModel & {BoundingBox: Part})
	local FloorService = Knit.GetService("FloorService")
	local num = tonumber(room.Name)
	
	if num and num >= 1 and num <= FloorDataGenerator.NumRooms then
		PlayerRoom.new(FloorService:GetPlayerIdFromRoomNumber(num), room.BoundingBox, room, 1)
	else
		Room.new(room.BoundingBox, room, 0)
	end
end

function RoomService.KnitStart(self: Service)
	self.PlayerAccessChanged:Connect(function(plr: Player, room: PlayerRoom.Class, access: boolean)
		self.Client.RoomAccessChanged:Fire(plr, room.model.Name, access)
		
		local chr = plr.Character
		local root = chr and chr:FindFirstChild("HumanoidRootPart")
		if not access and chr and room:IsCharacterInRoom(chr) and root and root:IsA("BasePart") then
			root.CFrame = room.model.ExitRoot.CFrame
		end
	end)
	
	PlayerRoom.RoomPlayerChanged:Connect(function(room: PlayerRoom.Class)
		self.Client.RoomPlayerChanged:FireAll(room:Serialize())
		
		for _, guestId in room.guests do
			local plr = Players:GetPlayerByUserId(guestId)

			if not plr then
				continue
			end
			
			self.PlayerAccessChanged:Fire(plr, room, room:CanAccess(plr.UserId))
		end
		
		if room.player then
			self.PlayerAccessChanged:Fire(room.player, room, true)
		end
	end)
	
	PlayerRoom.RoomGuestAdded:Connect(function(room: PlayerRoom.Class, guestId: number)		
		local plr = Players:GetPlayerByUserId(guestId)
		
		if not plr then
			return
		end
		
		self.PlayerAccessChanged:Fire(plr, room, true)
	end)
	
	PlayerRoom.RoomGuestRemoved:Connect(function(room: PlayerRoom.Class, guestId: number)		
		local plr = Players:GetPlayerByUserId(guestId)

		if not plr then
			return
		end

		self.PlayerAccessChanged:Fire(plr, room, false)
	end)
	
	
	for _, room in game.Workspace.Rooms:GetChildren() do
		if not room:IsA("Model") then
			continue
		end
		
		self:RegisterModel(room)
	end
end

function RoomService.Client:GetRooms(): {ClientPlayerRoom.Serialization}
	local rooms = {}
	PlayerRoom.ForEachRoom(function(room)
		table.insert(rooms, room:Serialize())
	end)
	return rooms
end

function RoomService.LastOnlineToPlantState(self: Service, lastOnline: number): Enums.PlantState
	local elapsed = os.time() - lastOnline
	local days = elapsed/(60 * 60 * 24)
	
	if days > self.Config.DeadPlantAge then
		return Enums.PlantState.Dead
	elseif days > self.Config.OldPlantAge then
		return Enums.PlantState.Old
	else
		return Enums.PlantState.Healthy
	end
end

function RoomService.Client:CanAccessRoom(player: Player, name: string): boolean?
	local room = PlayerRoom.GetRoomByModelName(name)
	if not room then return end
	
	return room:CanAccess(player.UserId)
end

function RoomService._onPlayerDataAddedToRoom(self: Service, playerData: FloorDataGenerator.PlayerData, roomInd: number)
	local room = PlayerRoom.GetRoomByModelName(tostring(roomInd))
	if not room then
		warn("ERROR: room with index "..roomInd.." not found!")
		return
	end
	room:SetPlayerId(playerData.UserId)
	room:SetPlantState(self:LastOnlineToPlantState(playerData.LastOnline))
	room:SetGuests(FloorDataGenerator.GetGuests(playerData))
	spawn(function()
		room:SetPlayerTitle(FloorDataGenerator.GetTitleFromPlayerDataAsync(playerData))
	end)
	self.Client.RoomChanged:FireAll(room:Serialize())
end

--[[
Parameters: number (the room number)
Returns: PlayerRoom (the corresponding room if it exists)
]]
function RoomService.GetPlayerFromRoomNumber(self: Service, roomNumber: number): Player?
	local playerRoom = PlayerRoom.GetRoomByModelName(tostring(roomNumber))
	
	if playerRoom then
		return playerRoom.player
	end
	
	return nil
end

return RoomService