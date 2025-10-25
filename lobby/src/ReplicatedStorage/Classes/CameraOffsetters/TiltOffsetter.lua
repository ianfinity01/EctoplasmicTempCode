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

-- CONSTANTS
local player = Players.LocalPlayer

-- CONTROLLERS
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)

local Tilt = {}
Tilt.__index = Tilt
Tilt.Priority = Enums.CameraOfsetterPriority.Core
Tilt.Config = {
	turnBaseMultiplier = 0.003,
	turnTiltMax = 7,
	moveBaseMultiplier = 2,
	moveTiltMax = 5,
	smoothing = 0.15
}

setmetatable(Tilt, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_settings: Settings.Class,
	turnTilt: number,
	moveTilt: number,
	lastIndex: number
}, Tilt)) & ParentClass.Class

function Tilt.new(): Class
	local self = setmetatable({}, Tilt) :: Class
	self:_init()

	return self
end

function Tilt._init(self: Class)
	ParentClass._init(self)
	
	self._settings = SettingsController:GetSettings()
	self.turnTilt = 0
	self.moveTilt = 0
end

function Tilt.Transform(self: Class, camera: PrimaryCamera.Class, cf: CFrame, deltaTime: number, frameIndex: number)
	if typeof(camera) ~= "table" or not camera.xVelocity or not camera.yVelocity then
		error("Tilt Offsetter must only be used on PrimaryCameras")
	end
	
	if self.lastIndex == frameIndex then
		error("Tilt Offsetter can only be on one camera at a time!")
	end
	self.lastIndex = frameIndex
	
	local turnSetrength = self._settings:Get(Enums.SettingsKey.TurnDirectionalTiltStrength) * Tilt.Config.turnBaseMultiplier
	local moveSetrength = self._settings:Get(Enums.SettingsKey.MoveDirectionalTiltStrength) * Tilt.Config.moveBaseMultiplier
	
	local alpha = 1 - math.exp(-deltaTime/Tilt.Config.smoothing)
	
	local targetTurn = math.sign(camera.xVelocity) * Tilt.Config.turnTiltMax * (1 - math.exp(-turnSetrength * math.abs(camera.xVelocity)/(Tilt.Config.turnTiltMax)))
	self.turnTilt = (targetTurn - self.turnTilt)*alpha + self.turnTilt
	
	local char: Model? = player.Character
	local humanoid: Humanoid? = char and char:FindFirstChildWhichIsA("Humanoid")
	local root: BasePart? = char and char:FindFirstChild("HumanoidRootPart") :: BasePart
	local relVelocity: Vector3? = (root and humanoid) and root.CFrame:VectorToObjectSpace(humanoid.MoveDirection)
	local moveVel: number? = relVelocity and -relVelocity.X
	
	local targetMove = moveVel and math.sign(moveVel) * Tilt.Config.turnTiltMax * (1 - math.exp(-moveSetrength * math.abs(moveVel)/(Tilt.Config.turnTiltMax))) or 0
	self.moveTilt = (targetMove - self.moveTilt)*alpha + self.moveTilt
	
	return cf * CFrame.Angles(0, 0, math.rad(self.turnTilt + self.moveTilt))
end

return Tilt