--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

local TransitionGradient = {}
TransitionGradient.__index = TransitionGradient

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(TransitionGradient, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	instance: UIGradient,
	pos: number,
	targetPos: number,
	speed: number,
	_frameConn: RBXScriptConnection,
	posChanged: EventEmitter.Class<number>
}, TransitionGradient)) & ParentComponent.Class
export type Component = typeof(TransitionGradient) & ParentComponent.Component

function TransitionGradient.new(instance: Instance) : Class
	local self = setmetatable({}, TransitionGradient) :: Class
	self:_init(instance)

	return self
end

function TransitionGradient._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)

	if not self.instance:IsA("UIGradient") then
		error(`{script.Name} components should only be on UIGradients!`)
	end
	
	self.pos = 0
	self.targetPos = 0
	self.speed = 0
	self.posChanged = EventEmitter.new()
	self._frameConn = RunService.RenderStepped:Connect(function(dt)
		self:_onFrame(dt)
	end)
end

function TransitionGradient.Set(self: Class, position: number)
	self.pos = position
	self.targetPos = position
end

function TransitionGradient.Transition(self: Class, position: number, speed: number)
	self.speed = speed
	self.targetPos = position
end

function TransitionGradient._onFrame(self: Class, deltaTime: number)
	local oldPos = self.pos
	
	if self.targetPos > self.pos then
		self.pos = math.min(self.targetPos, self.pos + deltaTime * self.speed)
	elseif self.targetPos < self.pos then
		self.pos = math.max(self.targetPos, self.pos - deltaTime * self.speed)
	end
	
	if self.pos ~= oldPos then
		self.posChanged:Fire(self.pos)
	end
	self:UpdateGradient()
end

function TransitionGradient.UpdateGradient(self: Class)
	local pos = math.clamp(self.pos, 0, 1)
	if pos == 0 then
		self.instance.Transparency = NumberSequence.new(0)
	elseif pos == 1 then
		self.instance.Transparency = NumberSequence.new(1)
	elseif self.instance:GetAttribute("DoubleTransition") then
		pos = math.clamp(pos/2, 0.001, 0.498)
		self.instance.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(pos, 1),
			NumberSequenceKeypoint.new(pos + 0.001, 0),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(0.5-pos + 0.499, 0),
			NumberSequenceKeypoint.new(0.5-pos + 0.5, 1),
			NumberSequenceKeypoint.new(1, 1)
		})
	else
		pos = math.clamp(1-pos, 0.001, 0.998)
		self.instance.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(pos, 0),
			NumberSequenceKeypoint.new(pos + 0.001, 1),
			NumberSequenceKeypoint.new(1, 1)
		})
	end
end

function TransitionGradient.Destroy(self: Class)
	self._frameConn:Disconnect()
	self.posChanged:Destroy()
	ParentComponent.Destroy(self)
end

return TransitionGradient :: Component