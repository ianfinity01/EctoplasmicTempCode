--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Main = require(ReplicatedStorage.LaptopCode.MainCode.Main)

-- CONTROLLERS
local RoomController = require(ReplicatedStorage.Controllers.RoomController)

-- CLASSES
local PlayerRoom = require(ReplicatedStorage.Classes.Map.PlayerRoom)

-- CONSTANTS
local player = Players.LocalPlayer
local gui = player.PlayerGui:WaitForChild("Laptop")

-- INITIALIZATION


-- CONTROLLER DEF
local LaptopController = {
	Name = "LaptopController"
}

-- TYPE DEF
export type Controller = typeof(LaptopController)

function LaptopController.KnitInit(self: Controller)
	gui.Adornee = nil
end

function LaptopController.KnitStart(self: Controller)
	Main:Start()
	
	if not RoomController.PlayerRoom then
		RoomController.PlayerRoomLoaded:Once(function(room: PlayerRoom.Class)
			self:_myRoomLoaded(room)
		end)
	else
		self:_myRoomLoaded(RoomController.PlayerRoom)
	end
end

function LaptopController._myRoomLoaded(self: Controller, room: PlayerRoom.Class)
	gui.Adornee = room.model.Laptop.Screen
end

function LaptopController.OnOpen(self: Controller)
	Main:Opened()
end

function LaptopController.OnClose(self: Controller)
	Main:Closed()
end

return LaptopController