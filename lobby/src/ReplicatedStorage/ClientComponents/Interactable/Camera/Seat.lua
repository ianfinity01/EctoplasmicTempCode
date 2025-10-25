--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local ChairCamera = require(ReplicatedStorage.Classes.Cameras.ChairCamera)
local OfficeChairCamera = require(ReplicatedStorage.Classes.Cameras.OfficeChairCamera)
local Camera = require(ReplicatedStorage.Classes.Core.Camera)
local Inventory = require(ReplicatedStorage.Classes.Core.Inventory)

-- CONTROLLERS
local CameraController = require(ReplicatedStorage.Controllers.CameraController)

local Seat = {}
Seat.__index = Seat
Seat.CurrentSeat = nil :: Class?

local ParentComponent = require(ReplicatedStorage.ClientComponents.Interactable.InteractableBase)
setmetatable(Seat, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	instance: ChairCamera.Seat
}, Seat)) & ParentComponent.Class
export type Component = typeof(Seat) & ParentComponent.Component

function Seat.new(instance: Instance) : Class
	local self = setmetatable({}, Seat) :: Class
	self:_init(instance)

	return self
end

function Seat._init(self: Class, instance: Instance)	
	ParentComponent._init(self, instance)
	
	if not self.instance:FindFirstChild("CamCF") or not self.instance:FindFirstChild("RootCF") or not self.instance.CamCF:IsA("Attachment") or not self.instance.RootCF:IsA("Attachment") then
		error(`{script.Name} must be on BaseParts with a CamCF and RootCF attachment on them.`)
	end
end

function Seat.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

function Seat.Interact(self: Class, castResult: RaycastResult)
	if self.instance:GetAttribute("LocalSitDisable") then
		return
	end
	
	if self.instance:GetAttribute("Taken") then
		return
	end
	
	local myInv = Inventory.GetExistingPlayerInventory()
	if not myInv or not myInv:CanSwap() then
		return
	end
	
	local cam: Camera.Class
	if self.instance.Name == "OfficeSeat" then
		cam = OfficeChairCamera.new(nil, self.instance)
	else
		cam = ChairCamera.new(nil, self.instance)
	end
	
	CameraController:SetCamera(cam)
end


return Seat :: Component