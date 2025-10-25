--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- CLASSES
local Door = require(ReplicatedStorage.ClientComponents.Doors.DoorBase)

-- CONTROLLERS
local ComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)
local CameraController = require(ReplicatedStorage.Controllers.CameraController)

local DoorHitbox = {}
DoorHitbox.__index = DoorHitbox
DoorHitbox.Config = {
	PointOffset = 4.375,
	SnapAngle = 5,
	Smoothing = 0.05
}

local ParentComponent = require(ReplicatedStorage.ClientComponents.Interactable.InteractableBase)
setmetatable(DoorHitbox, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	door: Door.Class,
	_dragging: boolean,
	_frameConn: RBXScriptConnection
}, DoorHitbox)) & ParentComponent.Class
export type Component = typeof(DoorHitbox) & ParentComponent.Component

function DoorHitbox.new(instance: Instance) : Class
	local self = setmetatable({}, DoorHitbox) :: Class
	self:_init(instance)

	return self
end

function DoorHitbox._init(self: Class, instance: Instance)
	if not instance.Parent or not instance.Parent:IsA("Model") then
		error("DoorHitbox objects must be parented to models!")
	end
	
	ParentComponent._init(self, instance)
	
	local door = ComponentController:GetComponentOnObjectWhichIsA(instance.Parent, Door) :: Door.Class
	if not door then
		error("No valid DoorBase object on parent of DoorHitbox.")
	end
	
	self.door = door
	
	self._frameConn = RunService.RenderStepped:Connect(function(dt)
		if not self._dragging then
			return
		end
		
		if self.door.locked or not self.door:IsUsing() then
			self._dragging = false
			return
		end
		
		self:DraggingFrame(dt)
	end)
end

function DoorHitbox.DraggingFrame(self: Class, deltaTime: number)
	local camCF = CameraController.MainCamera.cam.CFrame
	local pos = camCF.Position + camCF.LookVector*DoorHitbox.Config.PointOffset
	local closedHinge = self.door.instance.ClosedHinge
	local relPos = closedHinge.CFrame:PointToObjectSpace(pos)
	relPos *= Vector3.new(1, 0, 1)

	if relPos == Vector3.zero then
		return
	end

	relPos = relPos.Unit
	local angle = math.deg(math.acos(relPos:Dot(Vector3.new(0, 0, -1)))) * -math.sign(relPos.X)

	if math.abs(angle) < DoorHitbox.Config.SnapAngle then
		angle = 0
	end

	local alpha = 1 - math.exp(-deltaTime/DoorHitbox.Config.Smoothing)
	angle = (angle - self.door.currentAngle) * alpha + self.door.currentAngle
	
	self.door:SetAngle(angle)
end

function DoorHitbox.Interact(self: Class, res: RaycastResult)
	ParentComponent.Interact(self, res)
	
	if self.door.locked then
		return
	end
	
	self._dragging = true
	self.door:BeginUse()
end

function DoorHitbox.InteractEnd(self: Class)
	ParentComponent.InteractEnd(self)
	
	if not self._dragging then
		return
	end
	
	self._dragging = false
	self.door:EndUse()
end

function DoorHitbox.Destroy(self: Class)
	ParentComponent.Destroy(self)
	
	self._frameConn:Disconnect()
end

return DoorHitbox :: Component