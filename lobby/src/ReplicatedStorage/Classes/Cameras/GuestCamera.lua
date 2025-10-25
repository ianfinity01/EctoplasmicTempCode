--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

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
Camera.Config = {
	TransitionTime = 0.75
}
Camera.LockMouse = false

setmetatable(Camera, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_interactionDisabler: InteractionController.Disabler,
	introSequence: Sequence.Class,
	outroSequence: Sequence.Class?,
	screen: Screen,
	exitConn: RBXScriptConnection?,
	disabled: boolean,
	interactionText: InteractionTextController.Text?
}, Camera)) & ParentClass.Class

export type Screen = Model & {Screen: MeshPart, Cam: BasePart}

function Camera.new(camera: Camera?, screen: Screen): Class
	local self = setmetatable({}, Camera) :: Class
	self:_init(camera, screen)

	return self
end

function Camera._init(self: Class, camera: Camera?, screen: Screen)	
	ParentClass._init(self, camera)

	self.screen = screen
	self.disabled = false

	-- make sure the player cannot interact with anything while sitting
	self._interactionDisabler = InteractionController:CreateDisable()
	self.cam.CFrame = (CameraController.CurrentCamera or CameraController.MainCamera).cam.CFrame

	-- play the sitting animation
	self:SitIntro()

	self.introSequence.stopped:Once(function(canceled: boolean) -- whenever the sit animation finishes
		if canceled then
			return
		end

		-- allow the player to leave
		local exitBind = KeyBindController:GetKeybind(Enums.KeyBind.MoveBackward)
		self.exitConn = exitBind.pressed:Once(function()
			self:Disable()
		end)

		self.interactionText = InteractionTextController:AddInteraction(exitBind, "Leave Screen", Enums.InteractionTextPriority.Interaction)
	end)
end

function Camera.SitIntro(self: Class)
	self.introSequence = Sequence.new({
		{	-- PLAY THE INTRO ANIMATION
			tween = nil,
			Exec = function(stage, _)
				local targCF = self.screen.Cam.CFrame

				stage.tween = TweenService:Create(
					self.cam,
					TweenInfo.new(
						Camera.Config.TransitionTime,
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.InOut
					),
					{
						CFrame = targCF
					}
				)
				stage.tween:Play()
				wait(Camera.Config.TransitionTime)
			end,
			Cancel = function(stage, _)
				stage.tween:Cancel()
			end,
		}
	})
	self.introSequence:Run()
end

function Camera.OnFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	ParentClass.OnFrame(self, deltaTime, frameIndex, uncontrollability)
end

function Camera.ActiveFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	ParentClass.ActiveFrame(self, deltaTime, frameIndex, uncontrollability)
end

function Camera.InactiveFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	ParentClass.InactiveFrame(self, deltaTime, frameIndex, uncontrollability)
end

function Camera.Disable(self: Class)
	-- play the animation to leave the chair
	if self.disabled then
		return
	end

	if self.exitConn then
		self.exitConn:Disconnect()
		self.exitConn = nil
	end

	if self.interactionText then
		self.interactionText:Remove()
		self.interactionText = nil
	end

	local outro = Sequence.new({
		{	-- EXIT ANIMATION
			Exec = function(stage, _)
				local targCF = CameraController.MainCamera.cam.CFrame

				stage.tween = TweenService:Create(
					self.cam,
					TweenInfo.new(
						Camera.Config.TransitionTime,
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.InOut
					),
					{
						CFrame = targCF
					}
				)
				stage.tween:Play()
				wait(Camera.Config.TransitionTime)
			end,
			Cancel = function(stage, _)
				stage.tween:Cancel()
			end,
		}
	})
	outro:Run()
	outro.stopped:Once(function(canceled: boolean)
		if canceled then
			return
		end

		-- finish up
		self:Destroy()
	end)
	self.outroSequence = outro
end

-- for if the player dies, the exit animation finishes, or it needs to be canceled for some other reason
function Camera.Destroy(self: Class)
	if self.disabled then
		return
	end

	self.disabled = true

	-- remove the player's keybind to exit
	if self.exitConn then
		self.exitConn:Disconnect()
		self.exitConn = nil
	end

	if self.interactionText then
		self.interactionText:Remove()
		self.interactionText = nil
	end

	-- stop all animations
	if self.introSequence.running then
		self.introSequence:Cancel()
	end

	if self.outroSequence and self.outroSequence.running then
		self.outroSequence:Cancel()
	end

	self._interactionDisabler:Remove() -- re-enable interaction

	ParentClass.Destroy(self)
end

function Camera.CharacterDied(self: Class)
	ParentClass.CharacterDied(self)
	self:Destroy()
end

return Camera