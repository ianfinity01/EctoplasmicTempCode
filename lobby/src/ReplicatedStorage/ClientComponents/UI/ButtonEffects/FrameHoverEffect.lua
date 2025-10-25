--!strict
local FrameHoverEffect = {}
FrameHoverEffect.__index = FrameHoverEffect

local lerpSpeed = 7
local brightnessWeight = 0.25
local maxOffset = Vector2.new(0.25, -0.25)

local ParentComponent = require(script.Parent.HoverBase)
setmetatable(FrameHoverEffect, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	hoverFrame: GuiObject,
	animPos: number,
	instance: Instance
}, FrameHoverEffect)) & ParentComponent.Class
export type Component = typeof(FrameHoverEffect) & ParentComponent.Component

function FrameHoverEffect.new(instance: Instance) : Class
	local self = setmetatable({}, FrameHoverEffect) :: Class
	self:_init(instance)

	return self
end

function FrameHoverEffect._init(self: Class, instance: Instance & {UIGradient: UIGradient})
	ParentComponent._init(self, instance)

	local hoverFrame = self.instance:FindFirstChild("Hover")
	
	if not hoverFrame or not hoverFrame:IsA("GuiObject") then
		error(`There be a GuiObject called Hover inside an object to put a {script.Name} component on it`)
	end

	self.hoverFrame = hoverFrame
	self.hoverFrame.Transparency = 1
	self.animPos = 0
end

function FrameHoverEffect.UpdateAnimation(self: Class)
	self.hoverFrame.Transparency = 1 - math.clamp(self.animPos, 0, 1)
end

function FrameHoverEffect.OnFrame(self: Class, dt: number)
	local targetPos = 0
	if self.mouseDown then
		targetPos = -1
	elseif self.hovering then
		targetPos = 1
	end

	local delta = targetPos - (self.animPos or 0)
	if delta < 0.001 and delta > -0.001 then
		return
	end

	local alpha = 1 - 0.5^(dt * lerpSpeed)
	self.animPos = (targetPos - self.animPos) * alpha + self.animPos

	self:UpdateAnimation()
end

function FrameHoverEffect.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return FrameHoverEffect :: Component