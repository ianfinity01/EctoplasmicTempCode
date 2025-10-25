--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local PlayerRoom = require(ReplicatedStorage.Classes.Map.PlayerRoom)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONSTANTS
local player = Players.LocalPlayer

-- INITIALIZATION


-- CONTROLLER DEF
local RoomController = {
	Name = "RoomController",
	ActiveRoom = nil,
	PlayerRoom = nil :: PlayerRoom.Class?,
	PlayerRoomLoaded = EventEmitter.new() :: EventEmitter.Class<PlayerRoom.Class>
}

-- TYPE DEF
export type Controller = typeof(RoomController)

function RoomController.KnitStart(self: Controller)
	local RoomService = Knit.GetService("RoomService")

	RoomService.RoomPlayerChanged:Connect(function(serialization: PlayerRoom.Serialization)
		local room = PlayerRoom.GetRoomByModel(serialization.model)

		if not room then
			return
		end

		room:LoadSerialization(serialization)
	end)

	RoomService.RoomAccessChanged:Connect(function(roomName: string, access: boolean)
		local room = PlayerRoom.GetRoomByModelName(roomName)

		if not room then
			return
		end

		room:SetAccess(access)

		if not access and self.ActiveRoom == room then
			self:SetActiveRoom(PlayerRoom.GetAccessableRooms()[1])
		elseif access and not self.ActiveRoom then
			self:SetActiveRoom(room)
		end
	end)

	local roomDat = RoomService:GetRooms():expect()
	for _, serialization in roomDat do
		local room = PlayerRoom.new(serialization)
		if room.playerId == player.UserId then
			self.PlayerRoom = room
			self.PlayerRoomLoaded:Emit(room)
			self:PreparePlayerRoom()
		end

		task.spawn(function()
			local access = RoomService:CanAccessRoom(room.model.Name):expect()

			room:SetAccess(access)

			if access and not self.ActiveRoom then
				self:SetActiveRoom(room)
			end
		end)
	end
	
	RoomService.RoomChanged:Connect(function(serialization: PlayerRoom.Serialization)
		local room = PlayerRoom.GetRoomByModel(serialization.model)
		if not room then
			return
		end
		
		room:LoadSerialization(serialization)
		
		if room.playerId == player.UserId and self.PlayerRoom ~= (room :: PlayerRoom.Class?) then
			self.PlayerRoom = room
			self.PlayerRoomLoaded:Emit(room)
			self:PreparePlayerRoom()
		end
	end)
end

function RoomController.PreparePlayerRoom(self: Controller)
	if not self.PlayerRoom then
		return
	end
	
	self.PlayerRoom.model.Desk.Drawer.Interact:AddTag("DrawerOffice")
	self.PlayerRoom.model.OfficeChair.OfficeSeat:SetAttribute("LocalSitDisable", false)
	self.PlayerRoom.model.Laptop.Interact:AddTag("LaptopOffice")
end

function RoomController.SetActiveRoom(self: Controller, room: PlayerRoom.Class)
	if self.ActiveRoom == room then
		return
	end

	if self.ActiveRoom then
		self.ActiveRoom:Cull()
	end

	if room then
		room:UnCull()
	end
end

return RoomController