--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

local CupSource = {}
CupSource.__index = CupSource

local ParentComponent = require(ReplicatedStorage.ClientComponents.Interactable.InteractableBase)
setmetatable(CupSource, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{

}, CupSource)) & ParentComponent.Class
export type Component = typeof(CupSource) & ParentComponent.Component

function CupSource.new(instance: Instance) : Class
	local self = setmetatable({}, CupSource) :: Class
	self:_init(instance)

	return self
end

function CupSource._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
	
	
end

function CupSource.GetText(self: Class)
	return "Take Cup"
end

function CupSource.Interact(self: Class, castRes: RaycastResult)
	local ComponentService = Knit.GetService("ComponentService")
	
	ComponentService:Send(self.instance, script.Name)
end

function CupSource.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return CupSource :: Component