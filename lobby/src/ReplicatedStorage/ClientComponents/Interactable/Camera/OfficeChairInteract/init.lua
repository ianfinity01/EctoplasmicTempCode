--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CONTROLLERS
local InteractionController = require(ReplicatedStorage.Controllers.InteractionController)
local CameraController = require(ReplicatedStorage.Controllers.CameraController)

-- CLASSES
local OfficeChairCamera = require(ReplicatedStorage.Classes.Cameras.OfficeChairCamera)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

local ChairInteract = {}
ChairInteract.__index = ChairInteract

local ParentComponent = require(ReplicatedStorage.ClientComponents.Interactable.InteractableBase)
setmetatable(ChairInteract, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	enabled: boolean,
	_camChangeConn: EventEmitter.Connection,
	_subInteractConn: RBXScriptConnection?,
	_cam: OfficeChairCamera.Class?,
	_hoverChangeConn: RBXScriptConnection,
	hovering: boolean,
	instance: BasePart,
}, ChairInteract)) & ParentComponent.Class
export type Component = typeof(ChairInteract) & ParentComponent.Component

function ChairInteract.new(instance: Instance) : Class
	error(`Attempt to create object of abstract class {script.Name}.`)
end

function ChairInteract._init(self: Class, instance: Instance)
	if not instance:IsA("BasePart") then
		error("ChairInteract must be on a BasePart!")
	end
	
	ParentComponent._init(self, instance)

	self._camChangeConn = CameraController.CurrentCameraChanged:Connect(function()
		self:_updateCam()
	end)
	self:_updateCam()
	
	self._hoverChangeConn = InteractionController.HoverTargetChanged:Connect(function()
		self:_updateHover()
	end)
	self:_updateHover()
end

function ChairInteract._updateHover(self: Class)
	local isHovering = InteractionController.HoverTarget == self.instance :: BasePart and self.enabled

	if self.hovering == isHovering then
		return
	end
	
	self.hovering = isHovering
	if self.hovering then
		self:OnHover()
	else
		self:Unhover()
	end
end

function ChairInteract.OnHover(self: Class)
	
end

function ChairInteract.Unhover(self: Class)
	
end

function ChairInteract._updateCam(self: Class)
	local cam = CameraController.CurrentCamera
	local validCam = (cam and cam:IsA(OfficeChairCamera))

	if self._subInteractConn then
		self._subInteractConn:Disconnect()
		self._subInteractConn = nil
	end

	if validCam then
		local chairCam = cam :: OfficeChairCamera.Class
		self._cam = chairCam
		
		self._subInteractConn = chairCam.subInteractChanged:Connect(function()
			self:_updateEnabled()
		end)
	else
		self._cam = nil
	end
	
	self:_updateEnabled()
end

function ChairInteract._updateEnabled(self: Class)
	local cam = self._cam
	
	if not cam then
		self:_setEnabled(false)
		return
	end
	
	self:_setEnabled((cam :: OfficeChairCamera.Class).subInteractEnabled)	
end

function ChairInteract._setEnabled(self: Class, enabled: boolean)
	if self.enabled == enabled then
		return
	end
	
	self.enabled = enabled
	if enabled then
		self:OnEnable()
	else
		self:OnDisable()
	end
	self:_updateHover()
end

function ChairInteract.Destroy(self: Class)
	ParentComponent.Destroy(self)
	
	self._camChangeConn:Disconnect()
	self._hoverChangeConn:Disconnect()
	if self._subInteractConn then
		self._subInteractConn:Disconnect()
		self._subInteractConn = nil
	end
end

function ChairInteract.OnEnable(self: Class)
	self.instance.CanQuery = true
end

function ChairInteract.OnDisable(self: Class)
	self.instance.CanQuery = false
end

return ChairInteract :: Component