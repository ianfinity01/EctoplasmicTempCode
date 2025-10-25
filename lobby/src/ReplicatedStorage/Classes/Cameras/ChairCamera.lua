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
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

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
	TurnTime = 0.75,
	SitTime = 0.75,
	TurnOffset = 1,
	SmoothingScale = 1.5
}
Camera.HideCursor = true
Camera.ChairCam = nil :: Class?

setmetatable(Camera, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_interactionDisabler: InteractionController.Disabler,
	introSequence: Sequence.Class,
	outroSequence: Sequence.Class?,
	seat: Seat,
	anim: AnimationTrack?,
	exitConn: EventEmitter.Connection?,
	disabled: boolean,
	originalRootCF: CFrame?,
	xRot: number,
	yRot: number,
	unOffsetCF: CFrame?,
	_settings: Settings.Class,
	neckC1: CFrame?,
	_seatService: {[any]: any}, -- client service
	interactionText: InteractionTextController.Text?
}, Camera)) & ParentClass.Class

export type Seat = BasePart & {CamCF: Attachment, RootCF: Attachment}

function Camera.new(camera: Camera?, seat: Seat): Class
	local self = setmetatable({}, Camera) :: Class
	self:_init(camera, seat)

	return self
end

function Camera._init(self: Class, camera: Camera?, seat: Seat)
	if Camera.ChairCam then
		error("Only one ChairCamera can exist at a time.")
	end

	ParentClass._init(self, camera)

	Camera.ChairCam = self

	self.seat = seat
	self.disabled = false
	self._seatService = Knit.GetService("SeatService")

	-- make sure the player cannot interact with anything while sitting
	self._interactionDisabler = InteractionController:CreateDisable()

	self.cam.CFrame = (CameraController.CurrentCamera or CameraController.MainCamera).cam.CFrame
	self._settings = SettingsController:GetSettings()
	self.xRot = 0
	self.yRot = 0

	-- play the sitting animation
	self:SitIntro()

	self.introSequence.stopped:Once(function(canceled: boolean) -- whenever the sit animation finishes
		if canceled then
			return
		end

		-- allow the player to leave
		local exitBind = KeyBindController:GetKeybind(Enums.KeyBind.MoveForward)
		self.exitConn = exitBind.pressed:Once(function()
			self:Disable()
		end)

		self.interactionText = InteractionTextController:AddInteraction(exitBind, "Exit Chair", Enums.InteractionTextPriority.Interaction)
	end)
end

function Camera.SitIntro(self: Class)
	self.introSequence = Sequence.new({
		{	-- MAKE SURE THE PLAYER *CAN* SIT
			Exec = function(stage, sequence: Sequence.Class)
				local result = self._seatService:Sit(self.seat):expect()
				if not result then
					sequence:Cancel(true)
				end
			end,
			Cancel = function(_, _, destroy)
				if destroy then
					self:Destroy() -- cancel everything if they cannot
				end
			end,
		},
		{	-- PLAY THE TURNING ANIMATION
			tween = nil,
			Exec = function(stage, _)
				local targCF = self.seat.CamCF.WorldCFrame
				targCF += targCF.LookVector * Camera.Config.TurnOffset
				targCF += (self.cam.CFrame.Y - targCF.Position.Y) * Vector3.yAxis

				stage.tween = TweenService:Create(
					self.cam,
					TweenInfo.new(
						Camera.Config.TurnTime,
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.InOut
					),
					{
						CFrame = targCF
					}
				)
				stage.tween:Play()
				wait(Camera.Config.TurnTime)
			end,
			Cancel = function(stage, _)
				stage.tween:Cancel()
			end,
		},
		{	-- PLAY THE SIT DOWN ANIMATION
			Exec = function(stage, _)
				local targCF = self.seat.CamCF.WorldCFrame

				stage.tween = TweenService:Create(
					self.cam,
					TweenInfo.new(
						Camera.Config.SitTime,
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.InOut
					),
					{
						CFrame = targCF
					}
				)
				stage.tween:Play()
				wait(Camera.Config.SitTime)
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

	if self.introSequence.running or self.outroSequence or self.disabled then -- make sure the player is not in an animation
		return
	end

	-- handle mouse turning
	local sensitivity: number = self._settings:Get(Enums.SettingsKey.CameraSensitivity) * PrimaryCamera.Config.SensitivityScale
	local smoothing: number = self._settings:Get(Enums.SettingsKey.CameraSmoothing) * PrimaryCamera.Config.SmoothingScale * Camera.Config.SmoothingScale
	local movement: Vector2 = UserInputService:GetMouseDelta() * sensitivity
	
	smoothing += uncontrollability

	local oldX = self.xRot

	self.xRot = math.clamp(self.xRot - movement.X, -90, 90)
	self.yRot = math.clamp(self.yRot - movement.Y, -85, 85)

	local char = player.Character
	local torso = char and char:FindFirstChild("Torso")
	local neck: Motor6D = torso and torso:FindFirstChild("Neck")

	local baseOrientation = self.seat.CamCF.WorldOrientation
	local target = 
		CFrame.new(self.seat.CamCF.WorldPosition) *
		CFrame.fromOrientation(math.rad(self.yRot + baseOrientation.X), math.rad(self.xRot + baseOrientation.Y), math.rad(baseOrientation.Z))

	local baseCF = self.unOffsetCF
		and (self.unOffsetCF - self.unOffsetCF.Position + target.Position):Lerp(target, 
			smoothing > 0
			and 1 - math.exp(-deltaTime / smoothing)
			or 1
		)
		or target
	self.unOffsetCF = baseCF
	self.cam.CFrame = baseCF

	if neck then
		local c1 = self.neckC1 or neck.C1
		self.neckC1 = c1
		local newC1 = c1 * CFrame.Angles(0, 0, -math.rad(self.xRot))
		self._seatService.UpdateNeckC1:Fire(newC1)
	end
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
		{ 	-- SIT UP ANIMATION
			tween = nil,
			Exec = function(stage, _)
				local targCF = self.seat.CamCF.WorldCFrame
				targCF += targCF.LookVector * Camera.Config.TurnOffset
				targCF += (self.cam.CFrame.Y - targCF.Position.Y) * Vector3.yAxis

				stage.tween = TweenService:Create(
					self.cam,
					TweenInfo.new(
						Camera.Config.SitTime,
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.InOut
					),
					{
						CFrame = targCF
					}
				)
				stage.tween:Play()
				wait(Camera.Config.SitTime)
			end,
			Cancel = function(stage, _)
				stage.tween:Cancel()
			end,
		},
		{	-- TURN ANIMATION
			Exec = function(stage, _)
				local targCF = CameraController.MainCamera.cam.CFrame

				stage.tween = TweenService:Create(
					self.cam,
					TweenInfo.new(
						Camera.Config.TurnTime,
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.InOut
					),
					{
						CFrame = targCF
					}
				)
				stage.tween:Play()
				wait(Camera.Config.TurnTime)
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

	if Camera.ChairCam :: any == self then -- allow a new chairCam to be created
		Camera.ChairCam = nil
	end

	self._interactionDisabler:Remove() -- re-enable interaction

	-- tell the server to unsit the player
	self._seatService:UnSit():expect()

	ParentClass.Destroy(self)
end

function Camera.CharacterDied(self: Class)
	ParentClass.CharacterDied(self)
	self:Destroy()
end

return Camera