--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local Players = game:GetService("Players")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.CameraOffsetter)
local PrimaryCamera = require(ReplicatedStorage.Classes.Cameras.PrimaryCamera)
local Settings = require(ReplicatedStorage.Classes.Data.Settings)
local CameraShake = require(ReplicatedStorage.Classes.CameraOffsetters.CameraShake)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONSTANTS
local player = Players.LocalPlayer

-- CONTROLLERS
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)

local Bobble = {}
Bobble.__index = Bobble
Bobble.Priority = Enums.CameraOfsetterPriority.Core
Bobble.Config = {
	MinWalkspeed = 3,
	SpeedScale = 0.2,
	ShakeLength = 0.6,
	ShakeInLength = 0.15,
	StepStrength = 0.5,
	StepSpeed = 2,
	StepTilt = 1,
	StepT = 0.4,
	BobbleSize = 0.35,
	HorizontalScale = 0.5,
	PassiveStrength = 0.2,
	PassiveSpeedMultiplier = 0.2,
	PassiveTilt = 0.5,
}

setmetatable(Bobble, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_settings: Settings.Class,
	lastIndex: number,
	t: number,
	lastT: number,
	negative: boolean,
	stepShake: CameraShake.Class?,
	passiveShake: CameraShake.Class,
	stepped: EventEmitter.Class<>
}, Bobble)) & ParentClass.Class

function Bobble.new(): Class
	local self = setmetatable({}, Bobble) :: Class
	self:_init()
	
	return self
end

function Bobble._init(self: Class)
	ParentClass._init(self)
	
	self._settings = SettingsController:GetSettings()
	self.t = 0
	self.lastT = 0
	self.passiveShake = CameraShake.new(Bobble.Config.PassiveStrength, 0, 0, Bobble.Config.PassiveTilt)
	self.passiveShake.weightMultiplier = 0
	self.stepped = EventEmitter.new()
end

function Bobble.Transform(self: Class, camera: PrimaryCamera.Class, cf: CFrame, deltaTime: number, frameIndex: number)
	local char: Model? = player.Character
	local humanoid: Humanoid? = char and char:FindFirstChildWhichIsA("Humanoid")
	local speed: number = (humanoid and humanoid:GetAttribute("MovementSpeed")) or 0
	
	local strength = self._settings:Get(Enums.SettingsKey.CameraBobbingStrength)

	if frameIndex ~= self.lastIndex then		
		self.lastIndex = frameIndex
		self.lastT = self.t
		
		if speed > 0 then
			local delta = deltaTime * math.max(Bobble.Config.MinWalkspeed, speed) * Bobble.Config.SpeedScale
			self.t = self.t + delta
			if self.t >= 1 then
				self.t = self.t % 1
				self.negative = not self.negative
			end
			self.passiveShake.weightMultiplier = math.min(1, self.passiveShake.weightMultiplier + delta)
		else
			local delta = deltaTime * Bobble.Config.MinWalkspeed * Bobble.Config.SpeedScale
			self.passiveShake.weightMultiplier = math.max(0, self.passiveShake.weightMultiplier - delta)
			if self.t > Bobble.Config.StepT then
				self.t = math.min(1, (self.t + delta))
				if self.t == 1 then
					self.t = 0
				end
			else
				self.t = math.max(0, (self.t - delta))
			end
		end
		
		if self.t >= Bobble.Config.StepT and self.lastT < Bobble.Config.StepT then
			local length = 1/(math.max(Bobble.Config.MinWalkspeed, speed) * Bobble.Config.SpeedScale)
			local newShake = CameraShake.new(Bobble.Config.StepStrength * strength, Bobble.Config.StepSpeed, Bobble.Config.ShakeInLength*length, Bobble.Config.StepTilt)
			newShake:Stop(Bobble.Config.ShakeLength * length)
			self.stepShake = newShake
			self.stepped:Fire(not self.negative)
		end
		
		self.passiveShake.speed = math.max(speed, Bobble.Config.MinWalkspeed) * Bobble.Config.SpeedScale * Bobble.Config.PassiveSpeedMultiplier
		self.passiveShake.strength = Bobble.Config.PassiveStrength * strength	
	end
	
	if self.stepShake then
		cf = self.stepShake:Transform(camera, cf, deltaTime, frameIndex)
	end
	
	local theta = math.sin(self.t*math.pi) * math.pi/2
	return cf
		+ Vector3.yAxis * ((math.cos(theta)/2 - 0.5) * Bobble.Config.BobbleSize * strength)
		+ cf.RightVector * ((self.negative and -1 or 1)
			* (math.sin(theta)) * Bobble.Config.BobbleSize * Bobble.Config.HorizontalScale * strength)
end

return Bobble