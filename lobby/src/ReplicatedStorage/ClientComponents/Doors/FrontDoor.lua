--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local PlayerRoom = require(ReplicatedStorage.Classes.Map.PlayerRoom)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONTROLLERS
local RoomController = require(ReplicatedStorage.Controllers.RoomController)

local Door = {}
Door.__index = Door
Door.FrontDoors = {} :: {[PlayerRoom.Class]: {Class}}

local ParentComponent = require(ReplicatedStorage.ClientComponents.Doors.DoorBase)
setmetatable(Door, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	room: PlayerRoom.Class,
	_accessConn: EventEmitter.Connection
}, Door)) & ParentComponent.Class
export type Component = typeof(Door) & ParentComponent.Component

function Door.new(instance: Instance) : Class
	local self = setmetatable({}, Door) :: Class
	self:_init(instance)

	return self
end

function Door._init(self: Class, instance: Instance)
	if not instance.Parent or not instance.Parent:IsA("Model") then
		error("FrontDoors can only be on doors inside a room model.")
	end
	
	ParentComponent._init(self, instance)
	
	self.room = PlayerRoom.GetRoomByModelOrWait(instance.Parent :: Model)
	
	if not self.room.access then
		self:_lock()
	end
	
	self._accessConn = self.room.accessChanged:Connect(function()
		if self.room.access then
			self:_unlock()
		else
			self:_lock()
		end
	end)

	if not Door.FrontDoors[self.room] then
		Door.FrontDoors[self.room] = {}
	end
	table.insert(Door.FrontDoors[self.room], self)
end

function Door.SetAngle(self: Class, angle: number)
	ParentComponent.SetAngle(self, angle)
	
	if angle ~= 0 and RoomController.ActiveRoom ~= self.room then
		for room, doors in Door.FrontDoors do
			if room == self.room then
				continue
			end
			
			for _, door in doors do
				door:SetAngle(0)
			end
		end
		
		RoomController:SetActiveRoom(self.room)
	end
end

function Door._lock(self: Class)
	self:SetAngle(0)
	ParentComponent._lock(self)
end

function Door.Destroy(self: Class)
	ParentComponent.Destroy(self)
	
	self._accessConn:Disconnect()
	
	if Door.FrontDoors[self.room] then
		local ind = table.find(Door.FrontDoors[self.room], self)
		if ind then
			table.remove(Door.FrontDoors[self.room], ind)
			if #Door.FrontDoors[self.room] == 0 then
				Door.FrontDoors[self.room] = nil
			end
		end
	end
end

return Door :: Component