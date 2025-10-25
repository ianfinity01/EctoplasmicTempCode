--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- CLASSES
local Door = require(ReplicatedStorage.ClientComponents.Doors.FoldingDoorBase)

-- CONTROLLERS
local ComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)
local CameraController = require(ReplicatedStorage.Controllers.CameraController)

local DoorHitbox = {}
DoorHitbox.__index = DoorHitbox
DoorHitbox.Config = {
	PointOffset = 4.375,
	SnapDist = 0.2,
	Smoothing = 0.05
}

local ParentComponent = require(ReplicatedStorage.ClientComponents.Interactable.InteractableBase)
setmetatable(DoorHitbox, ParentComponent)

local preview = Instance.new("Part")
preview.Size = Vector3.new(0.1,0.1,0.1)
preview.Anchored = true
preview.CanCollide = false
preview.CanQuery = false
preview.CanTouch = false
preview.Shape = Enum.PartType.Ball
preview.TopSurface = Enum.SurfaceType.Smooth
preview.BottomSurface = Enum.SurfaceType.Smooth
preview.BrickColor = BrickColor.new("Really red")
preview.Parent = game.Workspace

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
	if not instance.Parent or not instance.Parent:IsA("BasePart") then
		error("FoldingDoorHitbox objects must be parented to BaseParts!")
	end
	
	ParentComponent._init(self, instance)
	
	local doorBasePart = if instance.Parent:FindFirstChild("Door") then instance.Parent else instance.Parent.Parent
	
	if not doorBasePart then
		error("FoldingDoorHitbox must be in a valid FoldingDoor")
	end
	
	local door = ComponentController:GetComponentOnObjectWhichIsA(doorBasePart, Door) :: Door.Class
	if not door then
		error("No valid FoldingDoorBase object on parent of FoldingDoorHitbox.")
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
	local planePoint = self.door.wallHinge
	local normal = self.door.normal
	local across = self.door.acrossDir
	local rayDir = camCF.LookVector
	local rayOri = camCF.Position
	
	if normal:Dot(rayDir) == 0 then
		return
	end
	
	local planeProj = rayOri - normal:Dot(rayOri - planePoint)*normal
	local delta = planeProj - rayOri
	
	local collision
	
	if delta == Vector3.zero then
		collision = rayOri
	else
		local t = if rayDir.X ~= 0 and delta.X ~= 0 then
			delta.X/rayDir.X
			elseif rayDir.Y ~= 0 and delta.Y ~= 0 then
			delta.Y/rayDir.Y
			else
			delta.Z/rayDir.Z
		collision = rayOri + rayDir * t
	end
	
	
	
	local dist = across:Dot(collision - planePoint)

	if dist - self.door.minDist < DoorHitbox.Config.SnapDist then
		dist = self.door.minDist
	end

	local alpha = 1 - math.exp(-deltaTime/DoorHitbox.Config.Smoothing)
	dist = (dist - self.door.currentDist) * alpha + self.door.currentDist
	
	self.door:SetDist(dist)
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