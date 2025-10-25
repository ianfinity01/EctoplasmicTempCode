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
local TierDat = require(ReplicatedStorage.Data.ItemStats.Camcorder)

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.Camera)
local Settings = require(ReplicatedStorage.Classes.Data.Settings)
local Sequence = require(ReplicatedStorage.Classes.Util.Sequence)
local PrimaryCamera = require(ReplicatedStorage.Classes.Cameras.PrimaryCamera)
local Camcorder = require(ReplicatedStorage.Classes.Items.Equipment.Camcorder)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Room = require(ReplicatedStorage.Classes.Map.Room)

-- CONSTANTS
local player = Players.LocalPlayer
local OverlayTemplate = script.CameraOverlay
local NVColorTemplate = script.NVColorCorrection

-- CONTROLELRS
local InteractionController = require(ReplicatedStorage.Controllers.InteractionController)
local CameraController = require(ReplicatedStorage.Controllers.CameraController)
local KeyBindController = require(ReplicatedStorage.Controllers.KeyBindController)
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)
local InteractionTextController = require(ReplicatedStorage.Controllers.InteractionTextController)

local Camera = {}
Camera.__index = Camera
Camera.LockMouse = false
Camera.Config = {
	FadeInTime = 1,
	FadeOutTime = 0.5
}
Camera._lastCamera = nil :: Camcorder.Class?

setmetatable(Camera, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_interactionDisabler: InteractionController.Disabler,
	_inIntro: boolean,
	_exitingIntro: boolean,
	IncludeViewmodel: boolean,
	_introGui: ScreenGui,
	HideCharacter: boolean,
	_overlay: typeof(OverlayTemplate)?,
	_currentCamcorder: Camcorder.Class?,
	_overlayConns: {EventEmitter.Connection},
	_NVColor: typeof(NVColorTemplate),
	_timeOnCam: number
}, Camera)) & ParentClass.Class

function Camera.new(camera: Camera?): Class
	local self = setmetatable({}, Camera) :: Class
	self:_init(camera)

	return self
end

function Camera._init(self: Class, camera: Camera?)
	ParentClass._init(self, camera)
	
	-- make sure the player cannot interact with anything doing this
	self._interactionDisabler = InteractionController:CreateDisable()
	self._inIntro = true
	self._exitingIntro = false
	self.IncludeViewmodel = true
	self.HideCharacter = true
	self._NVColor = NVColorTemplate:Clone()
	self._NVColor.Parent = Lighting
	self._NVColor.Enabled = false
	self._currentCamcorder = Camera._lastCamera
	self._timeOnCam = 0
	
	self._overlayConns = {}
	
	local mainCam = CameraController.MainCamera
	self.cam.CFrame = mainCam.cam.CFrame
end

function Camera.FadeIn(self: Class, length: number)
	if self._exitingIntro or not self._inIntro then
		return
	end
	
	self._exitingIntro = true
	
	self._introGui = Instance.new("ScreenGui", player.PlayerGui)
	self._introGui.ResetOnSpawn = false
	self._introGui.DisplayOrder = 999999
	self._introGui.IgnoreGuiInset = true
	local black = Instance.new("Frame", self._introGui)
	black.Size = UDim2.new(1, 0, 1, 0)
	black.BackgroundColor3 = Color3.new(0,0,0)
	black.BackgroundTransparency = 1
	black.BorderSizePixel = 0
	
	TweenService:Create(black, TweenInfo.new(length, Enum.EasingStyle.Linear), {
		BackgroundTransparency = 0
	}):Play()
	
	task.delay(length, function()
		if self._introGui.Parent ~= player.PlayerGui then
			return
		end
		
		self._inIntro = false
		self._exitingIntro = false
		self.IncludeViewmodel = false
		self.HideCharacter = false
		local overlay = OverlayTemplate:Clone()
		self._overlay = overlay
		overlay.Parent = player.PlayerGui
		overlay.Name = "CameraFeedOverlay"
		
		self:_handleOverlay()
		
		TweenService:Create(black, TweenInfo.new(Camera.Config.FadeInTime, Enum.EasingStyle.Linear), {
			BackgroundTransparency = 1
		}):Play()
	end)
end

function Camera._handleOverlay(self: Class)
	if not self._overlay then
		return
	end
	
	local NVBind = KeyBindController:GetKeybind(Enums.KeyBind.UseItem)
	local CycleBind = KeyBindController:GetKeybind(Enums.KeyBind.Interact)
	
	local function updateBindIcons()
		if not self._overlay then
			return
		end
		
		
		local bind = NVBind:Render() :: TextLabel
		self._overlay.BottomBar.NightVision.BindSpot:ClearAllChildren()
		bind.Name = "Bind"
		bind.Parent = self._overlay.BottomBar.NightVision.BindSpot
		bind.AnchorPoint = Vector2.new(0, 0.5)
		bind.Position = UDim2.new(0, 0, 0.5, 2)
		
		bind = CycleBind:Render() :: TextLabel
		local existingBind = self._overlay.BottomBar.Room.Scale.Cycle:FindFirstChild("Bind")
		if existingBind then
			existingBind:Destroy()
		end
		bind.Name = "Bind"
		bind.Parent = self._overlay.BottomBar.Room.Scale.Cycle
	end
	
	updateBindIcons()
	
	self._overlayConns = {
		self._overlay.Border.Exit.Activated:Connect(function()
			self:Destroy()
		end),
		self._overlay.BottomBar.NightVision.Activated:Connect(function()
			self:ToggleNightVision()
		end),
		self._overlay.BottomBar.NightVision.MouseButton2Down:Connect(function()
			self:ToggleNightVision()
		end),
		NVBind.pressed:Connect(function()
			self:ToggleNightVision()
		end),
		CycleBind.pressed:Connect(function()
			local validCams = {}
			for _, cam in Camcorder.Camcorders do
				local cf = cam:GetConnectionCF()
				if cf then
					table.insert(validCams, cam)
				end
			end
			local ind = self._currentCamcorder and table.find(validCams, self._currentCamcorder)
			if ind then
				ind += 1
				ind %= #validCams
				if ind == 0 then
					ind = #validCams
				end
				self._currentCamcorder = validCams[ind]
				self._timeOnCam = 0
			else
				self._currentCamcorder = validCams[1]
				self._timeOnCam = 0
			end
		end),
		NVBind.keysChanged:Connect(function()
			updateBindIcons()
		end),
		CycleBind.keysChanged:Connect(function()
			updateBindIcons()
		end),
	}
end

function Camera.ToggleNightVision(self: Class)
	if self._currentCamcorder then
		self._currentCamcorder.NightVision:Set(not self._currentCamcorder.NightVision:Get())
	end
end

function Camera.OnFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	ParentClass.OnFrame(self, deltaTime, frameIndex, uncontrollability)
	
	if self._inIntro then
		self.cam.CFrame = CameraController.MainCamera.cam.CFrame
		self.cam.FieldOfViewMode = CameraController.MainCamera.cam.FieldOfViewMode
		return
	end
	
	local numCams = 0
	local camIndex = 0
	
	local oldCamcorder = self._currentCamcorder
	self._currentCamcorder = nil
	for _, cam in Camcorder.Camcorders do
		local cf = cam:GetConnectionCF()
		if cf then
			numCams += 1
			if not self._currentCamcorder or cam == oldCamcorder then
				camIndex = numCams
				self._currentCamcorder = cam
				self.cam.CFrame = cf
			end
		end
	end
	
	if self._currentCamcorder and self._currentCamcorder == oldCamcorder then
		self._timeOnCam += deltaTime
	else
		self._timeOnCam = 0
	end
	
	if self._overlay then
		local disruption = self._currentCamcorder and 1 - self._currentCamcorder:GetClarity() or 0
		
		self._overlay.NoCams.Visible = not self._currentCamcorder
		self._overlay.BottomBar.Room.Scale.Index.Text = `{camIndex}/{numCams}`
		self._overlay.BottomBar.Timestamp.Text = `{os.date('%d')}:{os.date('%H')}:{os.date('%M')}:{os.date('%S')}`
		local active = self._currentCamcorder and self._currentCamcorder.NightVision:Get()
		self._overlay.BottomBar.NightVision.NightVision.Text = `NV: {active and "ACTIVE" or "INACTIVE"}`
		
		local tierDat = self._currentCamcorder and TierDat[self._currentCamcorder:GetTier()] or TierDat.Old
		self._overlay.Background.ImageTransparency = (tierDat.Static - 0)*(math.min(1, self._timeOnCam/tierDat.IntroTime) - disruption) + 0
		self._overlay.VerticalGlitch.ImageTransparency = (tierDat.Vertical - 0.25)*(math.min(1, 2*self._timeOnCam/tierDat.IntroTime) - disruption) + 0.25
		self.cam.FieldOfView = tierDat.FOV
		self._overlay.Static.Volume = (tierDat.StaticVolume - 0.8)*(math.min(1, self._timeOnCam/tierDat.IntroTime) - disruption) + 0.8
		
		if active then
			local tierDat = TierDat[self._currentCamcorder:GetTier()] or TierDat.Old
			Lighting.Ambient = tierDat.NVAmbient
			self._NVColor.Saturation = tierDat.NVSaturation
			self._NVColor.TintColor = tierDat.NVColor
			self._NVColor.Contrast = tierDat.NVContrast
			self._NVColor.Brightness = tierDat.NVBrightness
			self._NVColor.Enabled = true
		else
			Lighting.Ambient = Color3.new(0, 0, 0)
			self._NVColor.Enabled = false
		end
		
		if self._currentCamcorder then
			local currentRoom = Room.GetRoomPointIsIn(self.cam.CFrame.Position)
			self._overlay.BottomBar.Room.Text = currentRoom and currentRoom.model.Name or "Unknown"
		else
			self._overlay.BottomBar.Room.Text = "Unknown"
		end
	end
end

function Camera.IsInIntro(self: Class): boolean
	return self._inIntro
end

function Camera.ActiveFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	ParentClass.ActiveFrame(self, deltaTime, frameIndex, uncontrollability)
	
	if self._overlay then
		self._overlay.Enabled = true
	end
end

function Camera.InactiveFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	ParentClass.InactiveFrame(self, deltaTime, frameIndex, uncontrollability)
	
	if self._overlay then
		self._overlay.Enabled = false
	end
end

-- for if the player dies, the exit animation finishes, or it needs to be canceled for some other reason
function Camera.Destroy(self: Class)	
	self._interactionDisabler:Remove() -- re-enable interaction
	
	self._introGui:Destroy()
	
	if self._overlay then
		self._overlay:Destroy()
	end
	
	Camera._lastCamera = self._currentCamcorder
	
	for _, conn in self._overlayConns do
		(conn :: EventEmitter.Connection):Disconnect()
	end
	table.clear(self._overlayConns)
	
	if not self._inIntro then
		local outroGui = Instance.new("ScreenGui", player.PlayerGui)
		outroGui.ResetOnSpawn = false
		outroGui.DisplayOrder = 999999
		outroGui.IgnoreGuiInset = true
		local black = Instance.new("Frame", outroGui)
		black.Size = UDim2.new(1, 0, 1, 0)
		black.BackgroundColor3 = Color3.new(0,0,0)
		black.BackgroundTransparency = 0
		black.BorderSizePixel = 0
		TweenService:Create(black, TweenInfo.new(Camera.Config.FadeOutTime, Enum.EasingStyle.Linear), {
			BackgroundTransparency = 1
		}):Play()
		game.Debris:AddItem(outroGui, Camera.Config.FadeOutTime)
	end
	
	Lighting.Ambient = Color3.new(0,0,0)
	self._NVColor:Destroy()
	
	ParentClass.Destroy(self)
end

return Camera