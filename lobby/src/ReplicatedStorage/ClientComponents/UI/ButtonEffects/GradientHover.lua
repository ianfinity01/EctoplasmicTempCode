--!strict
local GradientHover = {}
GradientHover.__index = GradientHover

local lerpSpeed = 7
local brightnessWeight = 0.25
local maxOffset = Vector2.new(0.25, -0.25)

local ParentComponent = require(script.Parent.HoverBase)
setmetatable(GradientHover, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	baseOffset: Vector2,
	baseGradient: ColorSequence,
	animPos: number,
	instance: Instance & {UIGradient: UIGradient},
	lastAnimPos: number
}, GradientHover)) & ParentComponent.Class
export type Component = typeof(GradientHover) & ParentComponent.Component

function GradientHover.new(instance: Instance) : Class
	local self = setmetatable({}, GradientHover) :: Class
	self:_init(instance)
	
	return self
end

function GradientHover._init(self: Class, instance: Instance & {UIGradient: UIGradient})
	ParentComponent._init(self, instance)
	
	if not self.instance:FindFirstChild("UIGradient") then
		print(self.instance:GetFullName())
		error(`There be a UIGradient inside an object to put a {script.Name} component on it`)
	end
	
	self.baseOffset = self.instance.UIGradient.Offset
	self.baseGradient = self.instance.UIGradient.Color
	self.animPos = 0
end

function GradientHover.UpdateAnimation(self: Class)
	if not self.instance:FindFirstChild("UIGradient") then
		return
	end
	
	self.instance.UIGradient.Offset += (self.animPos - self.lastAnimPos) * maxOffset
	local keys = {}
	for i, key: ColorSequenceKeypoint in self.baseGradient.Keypoints do
		keys[i] = ColorSequenceKeypoint.new(key.Time,
			if self.animPos >= 0 then
				key.Value:Lerp(Color3.new(1,1,1), self.animPos*brightnessWeight)
				else
				key.Value:Lerp(Color3.new(0,0,0), -self.animPos*brightnessWeight))
	end

	self.instance.UIGradient.Color = ColorSequence.new(keys)
end

function GradientHover.OnFrame(self: Class, dt: number)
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
	self.lastAnimPos = self.animPos
	self.animPos = (targetPos - self.animPos) * alpha + self.animPos
	
	self:UpdateAnimation()
end

function GradientHover.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return GradientHover :: Component