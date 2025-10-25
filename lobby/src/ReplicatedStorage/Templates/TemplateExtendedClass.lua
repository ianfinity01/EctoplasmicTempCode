--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- CLASSES
local ParentClass = require(ReplicatedStorage.Templates.TemplateClass)

local TemplateClass = {}
TemplateClass.__index = TemplateClass

setmetatable(TemplateClass, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	
}, TemplateClass)) & ParentClass.Class

function TemplateClass.new(): Class
	local self = setmetatable({}, TemplateClass) :: Class
	self:_init()
	
	return self
end

function TemplateClass._init(self: Class)
	ParentClass._init(self)
end

return TemplateClass