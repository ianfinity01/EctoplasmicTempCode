--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local SyncedValue = require(ReplicatedStorage.Classes.Util.Net.SyncedValue)

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

local LightSwitch = {}
LightSwitch.__index = LightSwitch

local ParentComponent = require(ReplicatedStorage.ClientComponents.Interactable.InteractableBase)
setmetatable(LightSwitch, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	onVal: SyncedValue.Class<boolean>,
	_switch: LightSwitch,
	_conns: {RBXScriptConnection},
	uuid: string
}, LightSwitch)) & ParentComponent.Class
export type Component = typeof(LightSwitch) & ParentComponent.Component

export type LightSwitch = Model & {
	Connections: Folder,
	Interact: Part,
	Base: MeshPart,
	OnSwitch: MeshPart,
	OffSwitch: MeshPart
}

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
	if not f or not room or (roomsF ~= game.Workspace.Rooms and roomsF ~= ReplicatedStorage.CulledRooms)then
		error("Light switch tag not on an interact part in a switch in a switch folder in a room in the rooms folder.")
	end
	
	ParentComponent._init(self, instance)
	
	self._switch = instance.Parent :: LightSwitch
	
	repeat wait() until self._switch:GetAttribute("UUID")
	self.uuid = self._switch:GetAttribute("UUID")
	
	self.onVal = SyncedValue.new(self.uuid, SyncedValue.RETRIEVE(false), function(_, player: Player, val: boolean)
		return typeof(val) == "boolean", val
	end)
	
	self:Update()
	self._conns = {self.onVal.changed:Connect(function()
		self:Update()
	end)}
end

function LightSwitch.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

function LightSwitch.Update(self: Class)
	self:_updateSwitchPosition()
	
	for _, conn in self._switch.Connections:GetChildren() do
		if not conn:IsA("ObjectValue") or not conn.Value then
			continue
		end
		
		conn.Value:SetAttribute("On", self.onVal:Get())
	end
end

function LightSwitch._updateSwitchPosition(self: Class)
	self._switch.OnSwitch.Transparency = self.onVal:Get() and 0 or 1
	self._switch.OffSwitch.Transparency = (not self.onVal:Get()) and 0 or 1
end

function LightSwitch.Interact(self: Class, castRes: RaycastResult)
	ParentComponent.Interact(self, castRes)
	
	self.onVal:Set(not self.onVal:Get())
end

return LightSwitch :: Component