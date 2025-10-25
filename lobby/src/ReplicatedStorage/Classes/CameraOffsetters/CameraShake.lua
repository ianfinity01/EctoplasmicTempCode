--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local Players = game:GetService("Players")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.CameraOffsetter)
local Camera = require(ReplicatedStorage.Classes.Core.Camera)

-- CONSTANTS
local player = Players.LocalPlayer

-- CONTROLLERS
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)

local Shake = {}
Shake.__index = Shake
Shake.Priority = Enums.CameraOfsetterPriority.Effect
Shake.Config = {
	
}

setmetatable(Shake, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	strength: number,
	speed: number,
	_inT: number,
	_inL: number,
	_outT: number,
	_outL: number?,
	_xSeed: number,
	_ySeed: number,
	_zSeed: number,
	_tSeed: number,
	_t: number,
	tiltStrength: number,
	_weight: number,
	_lastInd: number,
	weightMultiplier: number,
	_scale: Vector3
}, Shake)) & ParentClass.Class

function Shake.new(strength: number, speed: number, easeIn: number?, tiltStrength: number?, scale: Vector3?): Class
	local self = setmetatable({}, Shake) :: Class
	self:_init(strength, speed, easeIn, tiltStrength, scale)

	return self
end

function Shake._init(self: Class, strength: number, speed: number, easeIn: number?, tiltStrength: number?, scale: Vector3?)
	ParentClass._init(self)
	
	self.strength = strength
	self.tiltStrength = tiltStrength or 0
	self.speed = speed
	self.weightMultiplier = 1
	self._inL = easeIn or 0
	self._inT = 0
	self._outT = 0
	self._outL = nil
	self._t = 0
	self._xSeed = math.random(-10000000, 10000000)
	self._ySeed = math.random(-10000000, 10000000)
	self._zSeed = math.random(-10000000, 10000000)
	self._tSeed = math.random(-10000000, 10000000)
	self._scale = scale or Vector3.one
end

function Shake.Stop(self: Class, easeOut: number?)
	self._outL = easeOut or 0
end

function Shake.SetScale(self: Class, scale: Vector3)
	self._scale = scale
end

function Shake.GetScale(self: Class): Vector3
	return self._scale
end

function Shake.CalculateWeight(self: Class, camera: Camera.Class, deltaTime: number)
	if self._inL ~= self._inT then
		self._inL = math.min(self._inT, self._inL + deltaTime)
	end

	local weight = self._inL > 0 and self._inT/self._inL or 1

	if self._outL then
		self._outT = math.min(self._outL, self._outT + deltaTime)
		if self._outT == self._outL then -- bobble is done
			camera:RemoveOffsetter(self)
			self._weight = 0
			return
		end
		weight *= 1 - self._outT/self._outL
	end
	
	self._weight = weight
end

function Shake.Transform(self: Class, camera: Camera.Class, cf: CFrame, deltaTime: number, frameIndex: number)
	if frameIndex ~= self._lastInd then
		self._lastInd = frameIndex
		self._t += deltaTime * self.speed
		self:CalculateWeight(camera, deltaTime)
	end
	
	local actualStrength = self.strength * self._weight * self.weightMultiplier
	local actualTiltStrength = self.tiltStrength * self._weight * self.weightMultiplier
	
	local x = actualStrength * math.noise(self._t, self._xSeed)
	local y = actualStrength * math.noise(self._t, self._ySeed)
	local z = actualStrength * math.noise(self._t, self._zSeed)
	local tilt = actualTiltStrength * math.noise(self._t, self._tSeed)
	
	return (cf * CFrame.Angles(0, 0, math.rad(tilt)) + Vector3.new(x, y, z) * self._scale)
end

return Shake