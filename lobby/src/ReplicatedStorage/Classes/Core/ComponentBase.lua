--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)

local Component = {}
Component.__index = Component
Component.Interactable = false
setmetatable(Component, ParentClass)

-- TYPEDEF
export type Class = typeof(setmetatable({}::{
	instance: Instance	
}, Component)) & ParentClass.Class
export type Component = typeof(Component)

function Component.new(instance: Instance): Class
	local self = setmetatable({}, Component) :: Class
	self:_init(instance)
	
	return self
end

function Component._init(self: Class, instance: Instance)
	ParentClass._init(self)
	self.instance = instance
end

function Component.Destroy(self: Class)
	
end

function Component.ServerSignal(self: Class, ...: any)
	
end

function Component.ClientSignal(self: Class, player: Player, ...: any)

end

return Component :: Component