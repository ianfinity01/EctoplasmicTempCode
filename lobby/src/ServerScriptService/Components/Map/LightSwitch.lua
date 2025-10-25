--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local HTTPService = game:GetService("HttpService")

-- CLASSES
local SyncedValue = require(ReplicatedStorage.Classes.Util.Net.SyncedValue)

local LightSwitch = {}
LightSwitch.__index = LightSwitch

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(LightSwitch, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	onVal: SyncedValue.Class<boolean>,
	uuid: string
}, LightSwitch)) & ParentComponent.Class
export type Component = typeof(LightSwitch) & ParentComponent.Component

function LightSwitch.new(instance: Instance) : Class
	local self = setmetatable({}, LightSwitch) :: Class
	self:_init(instance)

	return self
end

function LightSwitch._init(self: Class, instance: Instance)
	local s = instance.Parent
	local f = s and s.Parent
	local room = f and f.Parent
	local roomsF = room and room.Parent
	if not s or not room or (roomsF ~= game.Workspace.Rooms and roomsF ~= ReplicatedStorage.CulledRooms)then
		error("Light switch tag not on an interact part in a switch in a switch folder in a room in the rooms folder.")
	end
	
	ParentComponent._init(self, instance)
	
	self.uuid = HTTPService:GenerateGUID(false)
	s:SetAttribute("UUID", self.uuid)
	
	self.onVal = SyncedValue.new(self.uuid, false, function(_, player: Player, val: boolean)
		return typeof(val) == "boolean", val
	end)
end

function LightSwitch.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return LightSwitch :: Component