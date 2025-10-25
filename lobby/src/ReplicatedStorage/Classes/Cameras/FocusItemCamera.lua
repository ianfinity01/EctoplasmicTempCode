--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.Camera)
local Settings = require(ReplicatedStorage.Classes.Data.Settings)
local Sequence = require(ReplicatedStorage.Classes.Util.Sequence)
local PrimaryCamera = require(ReplicatedStorage.Classes.Cameras.PrimaryCamera)

-- CONSTANTS
local player = Players.LocalPlayer

-- CONTROLELRS
local InteractionController = require(ReplicatedStorage.Controllers.InteractionController)
local CameraController = require(ReplicatedStorage.Controllers.CameraController)
local KeyBindController = require(ReplicatedStorage.Controllers.KeyBindController)
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)
local InteractionTextController = require(ReplicatedStorage.Controllers.InteractionTextController)

local Camera = {}
Camera.__index = Camera
Camera.LockMouse = false
Camera.IncludeViewmodel = true
Camera.Config = {
	FadeTime = 1,
	LookDownAngle = 55
}

setmetatable(Camera, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_interactionDisabler: InteractionController.Disabler,
	_depthOfField: DepthOfFieldEffect
}, Camera)) & ParentClass.Class

function Camera.new(focusDist: number, camera: Camera?): Class
	local self = setmetatable({}, Camera) :: Class
	self:_init(focusDist, camera)

	return self
end

function Camera._init(self: Class, focusDist: number, camera: Camera?)
	ParentClass._init(self, camera)
	
	-- make sure the player cannot interact with anything doing this
	self._interactionDisabler = InteractionController:CreateDisable()
	self._depthOfField = Instance.new("DepthOfFieldEffect", Lighting)
	self._depthOfField.FocusDistance = 0
	self._depthOfField.InFocusRadius = focusDist + 0.1
	self._depthOfField.FarIntensity = 0
	self._depthOfField.NearIntensity = 0
	self._depthOfField.Name = "ItemFocusBlur"
	TweenService:Create(self._depthOfField, TweenInfo.new(Camera.Config.FadeTime, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		FarIntensity = 1
	}):Play()
	local mainCam = CameraController.MainCamera
	self.cam.CFrame = CFrame.new(mainCam.cam.CFrame.Position) * CFrame.fromOrientation(-math.rad(Camera.Config.LookDownAngle), math.rad(mainCam.xRot), 0)
	self.cam.FieldOfView = mainCam.cam.FieldOfView
	TweenService:Create(self.cam, TweenInfo.new(Camera.Config.FadeTime, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		FieldOfView = 60
	}):Play()
end

function Camera.OnFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	ParentClass.OnFrame(self, deltaTime, frameIndex, uncontrollability)
end

function Camera.ActiveFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	self._depthOfField.Enabled = true
	ParentClass.ActiveFrame(self, deltaTime, frameIndex, uncontrollability)
end

function Camera.InactiveFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	self._depthOfField.Enabled = false
	ParentClass.InactiveFrame(self, deltaTime, frameIndex, uncontrollability)
end

-- for if the player dies, the exit animation finishes, or it needs to be canceled for some other reason
function Camera.Destroy(self: Class)	
	self._interactionDisabler:Remove() -- re-enable interaction
	self._depthOfField:Destroy()
	
	ParentClass.Destroy(self)
end

return Camera