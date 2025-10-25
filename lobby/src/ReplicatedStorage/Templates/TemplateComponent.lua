--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Template = {}
Template.__index = Template

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(Template, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{

}, Template)) & ParentComponent.Class
export type Component = typeof(Template) & ParentComponent.Component

function Template.new(instance: Instance) : Class
	local self = setmetatable({}, Template) :: Class
	self:_init(instance)

	return self
end

function Template._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
	
	
end

function Template.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return Template :: Component