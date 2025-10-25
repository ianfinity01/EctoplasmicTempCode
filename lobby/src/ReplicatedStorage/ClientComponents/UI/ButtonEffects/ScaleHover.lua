--!strict
local ScaleHover = {}
ScaleHover.__index = ScaleHover

local lerpSpeed = 20
local maxOffset = 6

local ParentComponent = require(script.Parent.HoverBase)
setmetatable(ScaleHover, ParentComponent)

-- TYPEDEF
export type Class = typeof(setmetatable({}::{
	baseSize: UDim2,
	offset: number
}, ScaleHover)) & ParentComponent.Class
export type Component = typeof(ScaleHover) & ParentComponent.Component

function ScaleHover.new(instance: Instance): Class
	local self = setmetatable({}, ScaleHover) :: Class
	self:_init(instance)
	
	return self
end

function ScaleHover._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
	
	self.baseSize = self.instance.Size
	self.offset = 0
end

function ScaleHover.OnFrame(self: Class, dt: number)
	local sizeOffset = 0
	if self.mouseDown then
		sizeOffset -= maxOffset
	elseif self.hovering then
		sizeOffset += maxOffset
	end
	
	if sizeOffset == self.offset then
		return
	end
	
	local alpha = 1 - 0.5^(dt * lerpSpeed)
	self.offset = (sizeOffset - self.offset) * alpha + self.offset
	self.instance.Size = self.baseSize + UDim2.new(0, self.offset, 0, self.offset)
end

function ScaleHover.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return ScaleHover :: Component