--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.Camera)
local Settings = require(ReplicatedStorage.Classes.Data.Settings)
local Sequence = require(ReplicatedStorage.Classes.Util.Sequence)
local PrimaryCamera = require(ReplicatedStorage.Classes.Cameras.PrimaryCamera)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local BaseClass = require(ReplicatedStorage.BaseClass)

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
	IntroTurnTime = 0.5,
	SitTime = 0.75,
	TurnOffset = 1,
	SmoothingScale = 1.5,
	AngleCorrectTime = 0.5,
	ChairMove = 1,
	ScreenIntroTime = 0.75,
}
Camera.HideCursor = false
Camera.LockMouse = true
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
	interactionText: InteractionTextController.Text?,
	subInteractEnabled: boolean,
	subInteractChanged: EventEmitter.Class<boolean>,
	currentScreen: Screen?,
	_screenWeight: number,
	_lastScreenCF: CFrame?,
	_screenTime: number
}, Camera)) & ParentClass.Class
export type Screen = {
	OnFrame: (number) -> ()?,
	GetCFrame: () -> (CFrame),
	Exit: () -> ()?
}

type Seat = BasePart & {CamCF: Attachment, RootCF: Attachment, Parent: Model & {Root: BasePart}}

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
	self.subInteractEnabled = false
	self.subInteractChanged = EventEmitter.new()
	self._screenWeight = 0
	self._screenTime = 0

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
		local exitBind = KeyBindController:GetKeybind(Enums.KeyBind.MoveBackward)
		self.exitConn = exitBind.pressed:Connect(function()
			self:BackPressed()
		end)

		self.interactionText = InteractionTextController:AddInteraction(exitBind, "Exit Chair", Enums.InteractionTextPriority.InteractionScreen)
	end)
end

function Camera.SetScreen(self: Class, screen: Screen?): boolean
	if screen and not self.subInteractEnabled then
		return false
	end

	if self.currentScreen == screen then
		return true
	end
	if self.currentScreen then
		if self.currentScreen.Exit then
			self.currentScreen.Exit()
		end
		self.currentScreen = nil
	end
	self.currentScreen = screen

	self.LockMouse = not screen
	self.HideCursor = not not screen
	self.cursorSettingsChanged:Fire()

	if self.interactionText then
		self.interactionText:SetText(screen and "Back" or "Exit Chair" :: string)
	end
	return true
end

function Camera.BackPressed(self: Class)
	if self.currentScreen then
		if self._screenWeight ~= 1 then
			return
		end
		self:SetScreen(nil)
	else
		self:Disable()
	end
end

function Camera.SitIntro(self: Class)
	local rootStart = self.seat.Parent.Root.CFrame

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

				local rootCF: CFrame = self.seat.Parent.Root.CFrame
				local chairOffset: Vector3 = -Camera.Config.ChairMove * rootCF.LookVector
				local relRootCF: CFrame = rootCF:ToObjectSpace(self.seat.RootCF.WorldCFrame)

				local chairCF = CFrame.lookAt(rootCF.Position,
					self.cam.CFrame.Position * Vector3.new(1, 0, 1) + Vector3.yAxis*rootCF.Position.Y
				) + chairOffset
				local targCF = CFrame.lookAt(self.cam.CFrame.Position, (rootCF + chairOffset):ToWorldSpace(relRootCF).Position)

				stage.tween = TweenService:Create(
					self.cam,
					TweenInfo.new(
						Camera.Config.IntroTurnTime,
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.InOut
					),
					{
						CFrame = targCF
					}
				)
				stage.tween2 = TweenService:Create(
					self.seat.Parent.Root,
					TweenInfo.new(
						Camera.Config.IntroTurnTime,
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.InOut
					),
					{
						CFrame = chairCF
					}
				)

				stage.tween:Play()
				stage.tween2:Play()
				wait(Camera.Config.IntroTurnTime)
			end,
			Cancel = function(stage, _)
				stage.tween:Cancel()
				stage.tween2:Cancel()
				self.seat.Parent.Root.CFrame = rootStart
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
						Enum.EasingDirection.In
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
				self.seat.Parent.Root.CFrame = rootStart
			end,
		},
		{	-- TURN THE CHAIR BACK
			Exec = function(stage, _)
				stage.tween = TweenService:Create(
					self.seat.Parent.Root,
					TweenInfo.new(
						Camera.Config.TurnTime,
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.Out
					),
					{
						CFrame = rootStart
					}
				)
				stage.tween:Play()

				stage.conn = RunService.RenderStepped:Connect(function(deltaTime)
					self.cam.CFrame = self.seat.CamCF.WorldCFrame
				end)

				wait(Camera.Config.TurnTime)
				stage.conn:Disconnect()
			end,
			Cancel = function(stage, _)
				stage.tween:Cancel()
				stage.conn:Disconnect()
				self.seat.Parent.Root.CFrame = rootStart
			end,
		}
	})
	self.introSequence:Run()
end

function Camera.OnFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	ParentClass.OnFrame(self, deltaTime, frameIndex, uncontrollability)

end

function Camera._screenTransitionFunc(self: Class, reverse: boolean)
	local t = self._screenTime/Camera.Config.ScreenIntroTime
	if reverse then
		t = 1 - t
	end

	local val = math.sin(t*math.pi/2)
	if reverse then
		val = 1 - val
	end
	self._screenWeight = val
end

function Camera.ActiveFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	ParentClass.ActiveFrame(self, deltaTime, frameIndex, uncontrollability)

	if self.introSequence.running or self.outroSequence or self.disabled then -- make sure the player is not in an animation
		self:_setSubInteract(false)
		return
	end

	if self.currentScreen then
		if self.currentScreen.OnFrame then
			self.currentScreen.OnFrame(deltaTime)
		end
		self._lastScreenCF = self.currentScreen.GetCFrame()

		self._screenTime = math.min(Camera.Config.ScreenIntroTime, self._screenTime + deltaTime)
		self:_screenTransitionFunc(false)
	else
		self._screenTime = math.max(0, self._screenTime - deltaTime)
		self:_screenTransitionFunc(true)
	end

	self:_setSubInteract(self._screenWeight == 0)

	if self._screenWeight == 0 then
		self:HandleMouseInput(deltaTime)
	end

	local smoothing: number = self._settings:Get(Enums.SettingsKey.CameraSmoothing) * PrimaryCamera.Config.SmoothingScale * Camera.Config.SmoothingScale
	smoothing += uncontrollability

	local baseOrientation = self.seat.CamCF.WorldOrientation
	local target = 
		CFrame.new(self.seat.CamCF.WorldPosition) *
		CFrame.fromOrientation(math.rad(self.yRot + baseOrientation.X), math.rad(self.xRot + baseOrientation.Y), math.rad(baseOrientation.Z))

	local baseCF = self.unOffsetCF
		and (self.unOffsetCF - self.unOffsetCF.Position + target.Position):Lerp(target, 
			smoothing > 0
			and 1 - math.exp(-deltaTime / smoothing)
			or 1
		) or target
	self.unOffsetCF = baseCF

	if self._lastScreenCF then
		self.cam.CFrame = baseCF:Lerp(self._lastScreenCF, self._screenWeight)
	else
		self.cam.CFrame = baseCF
	end
end

function Camera.HandleMouseInput(self: Class, deltaTime: number)
	local sensitivity: number = self._settings:Get(Enums.SettingsKey.CameraSensitivity) * PrimaryCamera.Config.SensitivityScale
	local movement: Vector2 = UserInputService:GetMouseDelta() * sensitivity

	local oldX = self.xRot

	self.xRot = math.clamp(self.xRot - movement.X, -90, 90)
	self.yRot = math.clamp(self.yRot - movement.Y, -85, 85)
end

function Camera.InactiveFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	ParentClass.InactiveFrame(self, deltaTime, frameIndex, uncontrollability)
end

function Camera._setSubInteract(self: Class, val: boolean)
	if self.subInteractEnabled == val then
		return
	end

	self.subInteractEnabled = val
	self.subInteractChanged:Fire(val)
end

function Camera.Disable(self: Class)	
	-- play the animation to leave the chair
	if self.currentScreen then
		if self.currentScreen.Exit then
			self.currentScreen.Exit()
		end
		self.currentScreen = nil
	end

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

	self:_setSubInteract(false)

	local rootStart = self.seat.Parent.Root.CFrame

	local outro = Sequence.new({
		{ 	-- TURN CHAIR
			tween = nil,
			Exec = function(stage, _)
				stage.tween = TweenService:Create(
					self.cam,
					TweenInfo.new(
						Camera.Config.AngleCorrectTime,
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.InOut
					),
					{
						CFrame = self.seat.CamCF.WorldCFrame
					}
				)
				stage.tween:Play()
				wait(Camera.Config.AngleCorrectTime)
			end,
			Cancel = function(stage, _)
				stage.tween:Cancel()
			end,
		},
		{ 	-- TURN CHAIR
			tween = nil,
			Exec = function(stage, _)
				local rootCF = self.seat.Parent.Root.CFrame
				local chairCF = CFrame.lookAt(rootCF.Position,
					CameraController.MainCamera.cam.CFrame.Position * Vector3.new(1, 0, 1) + Vector3.yAxis*rootCF.Position.Y
				) - Camera.Config.ChairMove * rootCF.LookVector

				stage.tween = TweenService:Create(
					self.seat.Parent.Root,
					TweenInfo.new(
						Camera.Config.TurnTime,
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.InOut
					),
					{
						CFrame = chairCF
					}
				)
				stage.tween:Play()
				stage.conn = RunService.RenderStepped:Connect(function(deltaTime)
					self.cam.CFrame = self.seat.CamCF.WorldCFrame
				end)
				wait(Camera.Config.TurnTime)
				stage.conn:Disconnect()
			end,
			Cancel = function(stage, _)
				stage.tween:Cancel()
				stage.conn:Disconnect()
				self.seat.Parent.Root.CFrame = rootStart
			end,
		},
		{	-- SIT UP
			Exec = function(stage, _)
				local targCF = self.cam.CFrame.Rotation + CameraController.MainCamera.cam.CFrame.Position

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
				self.seat.Parent.Root.CFrame = rootStart
			end,
		},
		{	-- FINAL ROTATE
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
				stage.tween2 = TweenService:Create(
					self.seat.Parent.Root,
					TweenInfo.new(
						Camera.Config.TurnTime,
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.InOut
					),
					{
						CFrame = rootStart
					}
				)
				stage.tween:Play()
				stage.tween2:Play()
				wait(Camera.Config.TurnTime)
			end,
			Cancel = function(stage, _)
				stage.tween:Cancel()
				stage.tween2:Cancel()
				self.seat.Parent.Root.CFrame = rootStart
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
	self:_setSubInteract(false)
	self.subInteractChanged:Destroy()

	if self.currentScreen then
		if self.currentScreen.Exit then
			self.currentScreen.Exit()
		end
		self.currentScreen = nil
	end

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