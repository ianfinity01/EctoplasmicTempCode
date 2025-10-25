--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HTTPService = game:GetService("HttpService")
local Players = game:GetService("Players")

-- CONSTANTS
local player = Players.LocalPlayer

-- MODULES
local Weld = require(ReplicatedStorage.Modules.Weld)

-- CLASSES
local SyncedValue = require(ReplicatedStorage.Classes.Util.Net.SyncedValue)

local Door = {}
Door.__index = Door
Door.Config = {
	HandleAnimationLength = 0.25
}

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(Door, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	instance: Door,
	maxAngle: number,
	baseAngle: number,
	locked: boolean,
	currentAngle: number,
	_frameConn: RBXScriptConnection,
	_animationTrack: AnimationTrack?,
	_handleHeld: boolean
}, Door)) & ParentComponent.Class
export type Component = typeof(Door) & ParentComponent.Component

type Door = Model & {
	AnimationController: AnimationController & {
		Animator: Animator
	},
	Open: Animation,
	Main: BasePart & {
		Pivot: Attachment
	},
	Hitbox: BasePart,
	Hinge: BasePart & {Attachment: Attachment},
	VisualHinge: BasePart,
	TargetHinge: BasePart & {Attachment: Attachment},
	ClosedHinge: BasePart,
	AlignPosition: AlignPosition,
	AlignOrientation: AlignOrientation
}

function Door.new(instance: Instance) : Class
	local self = setmetatable({}, Door) :: Class
	self:_init(instance)

	return self
end

function Door._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
	
	self._handleHeld = false
	
	self.currentAngle = 0
	self.locked = false
	self.maxAngle = self.instance:GetAttribute("MaxAngle") or 90	
	self:_setup()
	
	if self.instance:FindFirstChild("AnimationController") and self.instance:FindFirstChild("Open") then
		self._animationTrack = self.instance.AnimationController.Animator:LoadAnimation(self.instance.Open)
	end
	
	self.baseAngle = self.instance.TargetHinge.Orientation.Y
	
	self._frameConn = RunService.RenderStepped:Connect(function(dt)
		self.instance.VisualHinge.CFrame = self.instance.Hinge.CFrame
	end)
	
	self:_updateAngle(0)
end

function Door._updateAngle(self: Class, angle: number)
	self.currentAngle = angle
	local oldOrientation = self.instance.TargetHinge.Orientation
	self.instance.TargetHinge.Orientation = Vector3.new(
		oldOrientation.X,
		self.baseAngle + math.clamp(angle, math.min(0, self.maxAngle), math.max(0, self.maxAngle)),
		oldOrientation.Z
	)
end

function Door._setup(self: Class)
	for _, descendant in self.instance:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.Anchored = false
		end
	end
	
	local hitbox: BasePart = Instance.new("Part")
	hitbox.Name = "Hitbox"
	hitbox.Parent = self.instance
	hitbox.CanCollide = true
	hitbox.CanQuery = true
	hitbox.CanTouch = true
	hitbox.Anchored = false
	hitbox.CastShadow = false
	hitbox.Transparency = 1
	hitbox.CollisionGroup = "Door"
	hitbox.CFrame = self.instance.Main.CFrame
	hitbox.Size = self.instance.Main.Size
	hitbox:AddTag("DoorHitbox")
	
	local hinge = Instance.new("Part", self.instance)
	hinge.Name = "Hinge"
	hinge.CanCollide = false
	hinge.CanQuery = false
	hinge.CanTouch = false
	hinge.Anchored = false
	hinge.CastShadow = false
	hinge.Transparency = 1
	hinge.CFrame = self.instance.Main.Pivot.WorldCFrame
	hinge.Size = Vector3.new(0.1, 0.1, 0.1)
	
	local targetHinge = hinge:Clone()
	targetHinge.Name = "TargetHinge"
	targetHinge.Parent = self.instance
	targetHinge.Anchored = true
	
	local closedHinge = hinge:Clone()
	closedHinge.Name = "ClosedHinge"
	closedHinge.Parent = self.instance
	closedHinge.Anchored = true
	
	local visualHinge = hinge:Clone()
	visualHinge.Name = "VisualHinge"
	visualHinge.Parent = self.instance
	visualHinge.Anchored = true

	Weld(hinge, hitbox)
	Weld(visualHinge, self.instance.Main)
	
	local a0 = Instance.new("Attachment", hinge)
	local a1 = Instance.new("Attachment", targetHinge)
	
	local AlignPosition = Instance.new("AlignPosition", self.instance)
	AlignPosition.Attachment0 = a0
	AlignPosition.Attachment1 = a1
	AlignPosition.RigidityEnabled = true
	
	local AlignOrientation = Instance.new("AlignOrientation", self.instance)
	AlignOrientation.Attachment0 = a0
	AlignOrientation.Attachment1 = a1
	AlignOrientation.RigidityEnabled = true
end

function Door._setHandleHeld(self: Class, held: boolean)
	if held and not self._handleHeld then
		self._handleHeld = true
		if self._animationTrack then
			self._animationTrack:Play(Door.Config.HandleAnimationLength)
		end
	elseif not held and self._handleHeld then
		self._handleHeld = false
		if self._animationTrack then
			self._animationTrack:Stop(Door.Config.HandleAnimationLength)
		end
	end
end

function Door.BeginUse(self: Class)
	if self.locked then
		return
	end
	
	self:_setHandleHeld(true)
end

function Door.EndUse(self: Class)
	self:_setHandleHeld(false)
end

function Door.IsUsing(self: Class)
	return self._handleHeld
end

function Door.SetAngle(self: Class, angle: number)
	self:_updateAngle(angle)
end

function Door._lock(self: Class)
	if self.locked then
		return
	end
	
	self.locked = true
	self:EndUse()
end

function Door._unlock(self: Class)
	if not self.locked then
		return
	end
	
	self.locked = false
end

function Door.Destroy(self: Class)
	ParentComponent.Destroy(self)
	
	self._frameConn:Disconnect()
	if self._animationTrack then
		self._animationTrack:Stop(0)
		self._animationTrack:Destroy()
		self._animationTrack = nil
	end
	self.instance.Hinge:Destroy()
	self.instance.VisualHinge:Destroy()
	self.instance.TargetHinge:Destroy()
	self.instance.AlignPosition:Destroy()
	self.instance.AlignOrientation:Destroy()
	self.instance.Hitbox:Destroy()
	self.instance.ClosedHinge:Destroy()
end

return Door :: Component