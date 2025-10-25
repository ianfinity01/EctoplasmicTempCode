--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.Camera)
local Settings = require(ReplicatedStorage.Classes.Data.Settings)
local Offsetter = require(ReplicatedStorage.Classes.Core.CameraOffsetter)
local LockManager = require(ReplicatedStorage.Classes.Util.LockManagerLite)

-- CONSTANTS
local player = Players.LocalPlayer

-- CONTROLELRS
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)

local Camera = {}
Camera.__index = Camera
Camera.HideCharacter = true
Camera.Config = {
	HeadOffset = 1.8,
	SensitivityScale = 0.065,
	SmoothingScale = 0.0139,
	TurnTiltScale = 0.1,
	CrouchCameraOffset = -1.35,
	VerticalSmoothingScale = 0.25
}
Camera.IncludeViewmodel = true

setmetatable(Camera, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_settings: Settings.Class,
	xRot: number,
	yRot: number,
	xVelocity: number,
	yVelocity: number,
	lastRootCF: CFrame,
	camCF: CFrame?,
	lastCrouching: boolean,
	verticalOffset: number,
	_lastRoot: BasePart?,
	animLocker: LockManager.Class
}, Camera)) & ParentClass.Class

function Camera.new(camera: Camera?): Class
	local self = setmetatable({}, Camera) :: Class
	self:_init(camera)

	return self
end

function Camera._init(self: Class, camera: Camera?)
	ParentClass._init(self, camera)
	
	self.animLocker = LockManager.new()
	self._settings = SettingsController:GetSettings()
	self.lastRootCF = CFrame.new()
	self.camCF = nil
	self.xRot = -90
	self.yRot = 0
	self.xVelocity = 0
	self.yVelocity = 0
	self.hideSelf = true
	self.lastCrouching = false
	self.verticalOffset = 0
	self._lastRoot = nil
end

function Camera.updateRoot(self: Class)
	local char = player.Character

	if not char then
		return
	end
	
	self.lastCrouching = char:GetAttribute("Crouching")

	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		self._lastRoot = nil
		return
	end
	
	self.lastRootCF = root.CFrame
	if self._lastRoot ~= root then
		self._lastRoot = root
		self.xRot = root.Orientation.Y
	end
end

function Camera.OnFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	ParentClass.OnFrame(self, deltaTime, frameIndex, uncontrollability)
	
	self:updateRoot()
end

function Camera.ActiveFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	ParentClass.ActiveFrame(self, deltaTime, frameIndex, uncontrollability)
	
	local sensitivity: number = self._settings:Get(Enums.SettingsKey.CameraSensitivity) * Camera.Config.SensitivityScale
	local smoothing: number = self._settings:Get(Enums.SettingsKey.CameraSmoothing) * Camera.Config.SmoothingScale
	
	smoothing += uncontrollability
	
	local movement: Vector2 = UserInputService:GetMouseDelta() * sensitivity
	
	if self.animLocker:IsLocked() then
		movement = Vector2.zero
	end
	
	local oldY = self.yRot
	
	self.xRot = (self.xRot - movement.X) % 360
	self.yRot = math.clamp(self.yRot - movement.Y, -85, 85)
	self.xVelocity = -movement.X/deltaTime
	self.yVelocity = (oldY - self.yRot)/deltaTime
	
	if self.animLocker:IsLocked() then
		self.yRot = 0
		self.yVelocity = 0
	end
	
	local target = self.lastCrouching and Camera.Config.CrouchCameraOffset or 0
	local delta = 1 - math.exp(-deltaTime / Camera.Config.VerticalSmoothingScale)
	self.verticalOffset = (target - self.verticalOffset)*delta + self.verticalOffset
	
	local target = 
		CFrame.new(self.lastRootCF.Position + (Camera.Config.HeadOffset + self.verticalOffset) * Vector3.yAxis) *
		CFrame.fromOrientation(math.rad(self.yRot), math.rad(self.xRot), 0)
	
	local alpha = smoothing > 0
		and 1 - math.exp(-deltaTime / smoothing)
		or 1
	
	local newCF = self.camCF
		and (self.camCF - self.camCF.Position + target.Position):Lerp(target, alpha)
		or target
	self.camCF = newCF
	self.cam.CFrame = newCF
end


function Camera.InactiveFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	ParentClass.InactiveFrame(self, deltaTime, frameIndex, uncontrollability)
	
	self.xVelocity = 0
	self.yVelocity = 0
end

return Camera