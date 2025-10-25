--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

local CoffeeSink = {}
CoffeeSink.__index = CoffeeSink

local ParentComponent = require(ReplicatedStorage.ClientComponents.Interactable.InteractableBase)
setmetatable(CoffeeSink, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{

}, CoffeeSink)) & ParentComponent.Class
export type Component = typeof(CoffeeSink) & ParentComponent.Component

function CoffeeSink.new(instance: Instance) : Class
	local self = setmetatable({}, CoffeeSink) :: Class
	self:_init(instance)

	return self
end

function CoffeeSink._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
	
	
end

function CoffeeSink.GetText(self: Class)
	return "Drain Coffee"
end

function CoffeeSink.Interact(self: Class, castRes: RaycastResult)
	local ComponentService = Knit.GetService("ComponentService")
	
	ComponentService:Send(self.instance, script.Name)
end

function CoffeeSink.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return CoffeeSink :: Component