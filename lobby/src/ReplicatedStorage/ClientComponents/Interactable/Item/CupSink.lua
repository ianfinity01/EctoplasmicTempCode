--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

local CupSink = {}
CupSink.__index = CupSink

local ParentComponent = require(ReplicatedStorage.ClientComponents.Interactable.InteractableBase)
setmetatable(CupSink, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{

}, CupSink)) & ParentComponent.Class
export type Component = typeof(CupSink) & ParentComponent.Component

function CupSink.new(instance: Instance) : Class
	local self = setmetatable({}, CupSink) :: Class
	self:_init(instance)

	return self
end

function CupSink._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
	
	
end

function CupSink.GetText(self: Class)
	return "Put Away Cup"
end

function CupSink.Interact(self: Class, castRes: RaycastResult)
	local ComponentService = Knit.GetService("ComponentService")
	
	ComponentService:Send(self.instance, script.Name)
end

function CupSink.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return CupSink :: Component