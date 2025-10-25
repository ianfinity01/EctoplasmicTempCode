--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local GuestCamera = require(ReplicatedStorage.Classes.Cameras.GuestCamera)

-- CONTROLLERS
local CameraController = require(ReplicatedStorage.Controllers.CameraController)

local GuestScreen = {}
GuestScreen.__index = GuestScreen
GuestScreen.CurrentSeat = nil :: Class?

local ParentComponent = require(ReplicatedStorage.ClientComponents.Interactable.InteractableBase)
setmetatable(GuestScreen, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	instance: BasePart,
	screen: GuestCamera.Screen
}, GuestScreen)) & ParentComponent.Class
export type Component = typeof(GuestScreen) & ParentComponent.Component

function GuestScreen.new(instance: Instance) : Class
	local self = setmetatable({}, GuestScreen) :: Class
	self:_init(instance)

	return self
end

function GuestScreen._init(self: Class, instance: Instance)	
	ParentComponent._init(self, instance)
	
	self.screen = self.instance.Parent :: GuestCamera.Screen
	
	if not self.screen:FindFirstChild("Cam") or not self.screen:FindFirstChild("Screen") or not self.screen.Cam:IsA("BasePart") or not self.screen.Screen:IsA("BasePart") then
		error(`{script.Name} must be on BaseParts inside a ScreenModel with a Cam and Screen part in it.`)
	end
end

function GuestScreen.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

function GuestScreen.Interact(self: Class, castResult: RaycastResult)
	ParentComponent.Interact(self, castResult)
	
	local cam = GuestCamera.new(nil, self.screen)
	CameraController:SetCamera(cam)
end


return GuestScreen :: Component