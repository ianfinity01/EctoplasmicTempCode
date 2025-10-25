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

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(Door, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	instance: Door,
	maxDist: number,
	locked: boolean,
	currentDist: number,
	_frameConn: RBXScriptConnection,
	_handleHeld: boolean,
	direction: boolean,
	minDist: number,
	L1: number,
	L2: number,
	baseCF1: CFrame,
	baseCF2: CFrame,
	wallHinge: Vector3,
	acrossDir: Vector3,
	normal: Vector3
}, Door)) & ParentComponent.Class
export type Component = typeof(Door) & ParentComponent.Component

type Door = BasePart & {
	Hitbox: Part,
	TargetHinge: Part & {
		Attachment: Attachment
	},
	AlignOrientation: AlignOrientation,
	Door: BasePart & {
		Hitbox: Part,
		TargetHinge: Part & {
			Attachment: Attachment
		},
		AlignOrientation: AlignOrientation
	}
}

function Door.new(instance: Instance) : Class
	local self = setmetatable({}, Door) :: Class
	self:_init(instance)

	return self
end

function Door._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
	
	self._handleHeld = false

	self.direction = not not instance:GetAttribute("Direction")
	self.locked = false
	self:_setup()
	
	self._frameConn = RunService.Heartbeat:Connect(function(dt)
		self.instance.CFrame = self.instance.Hitbox.CFrame
		self.instance.Door.CFrame = self.instance.Door.Hitbox.CFrame
	end)
	
	self:_updateDist(self.maxDist)
end

function Door._updateDist(self: Class, dist: number)
	dist = math.clamp(dist, self.minDist, self.maxDist)
	self.currentDist = dist

	local a1 = math.min(math.acos(
		(dist*dist + self.L1*self.L1 - self.L2*self.L2)/(2*dist*self.L1)
		), math.rad(90))
	local a2 = (math.asin(math.sin(a1)*self.L1/self.L2))
	
	if a1 ~= a1 or a2 ~= a2 then
		a1, a2 = math.rad(90), math.rad(90)
	end
	
	self.instance.TargetHinge.CFrame = self.baseCF1 * CFrame.Angles((self.direction and 1 or -1) * a1, 0, 0)
	self.instance.Door.TargetHinge.CFrame = self.baseCF2 * CFrame.Angles((self.direction and -1 or 1) * a2, 0, 0)
end

function Door._setup(self: Class)
	for _, d in pairs(self.instance:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanTouch = false
			d.CanQuery = false
			d.CanCollide = false
		end
	end
	
	self.instance.Anchored = true
	self.instance.Door.Anchored = true

	self.L1 = self.instance.Size.X
	self.L2 = self.instance.Door.Size.X
	
	local hitbox: BasePart = Instance.new("Part")
	hitbox.Name = "Hitbox"
	hitbox.Parent = self.instance
	hitbox.CanCollide = true
	hitbox.CanQuery = true
	hitbox.CanTouch = true
	hitbox.Anchored = false
	hitbox.CastShadow = false
	hitbox.Transparency = 1
	hitbox.CollisionGroup = "FoldingDoor"
	hitbox.CFrame = self.instance.CFrame
	hitbox.Size = self.instance.Size
	hitbox:AddTag("FoldingDoorHitbox")
	
	local hitbox2: BasePart = hitbox:Clone()
	hitbox2.Parent = self.instance.Door
	hitbox2.CFrame = self.instance.Door.CFrame
	hitbox2.Size = self.instance.Door.Size
	
	local hinge = Instance.new("HingeConstraint", self.instance)
	hinge.Name = "OuterHinge"
	local hinge2 = Instance.new("HingeConstraint", self.instance.Door)
	hinge.Name = "InnerHinge"
	
	local targetHinge = Instance.new("Part")
	targetHinge.Name = "TargetHinge"
	targetHinge.Parent = self.instance
	targetHinge.CanCollide = false
	targetHinge.CanQuery = false
	targetHinge.CanTouch = false
	targetHinge.Anchored = true
	targetHinge.CastShadow = false
	targetHinge.Transparency = 1
	targetHinge.Size = Vector3.new(0.5, 0.5, 0.5)
	
	local avg = (self.instance.Position + self.instance.Door.Position)/2
	avg -= self.instance.CFrame.LookVector * self.instance.Size.Z/2
	
	local targetHinge2 = targetHinge:Clone()
	targetHinge2.Parent = self.instance.Door
	
	local a0 = Instance.new("Attachment", hitbox)
	local a1 = Instance.new("Attachment", targetHinge)
	
	local relAvg = self.instance.CFrame:PointToObjectSpace(avg)
	relAvg *= Vector3.new(-1, 1, -1)
	local otherSide = self.instance.CFrame:PointToWorldSpace(relAvg)
	relAvg *= Vector3.new(-1, 1, 1)
	local sameSide = self.instance.CFrame:PointToWorldSpace(relAvg)
	
	self.wallHinge = otherSide
	self.acrossDir = (sameSide - otherSide).Unit
	self.normal = self.instance.CFrame.LookVector
	
	a0.WorldPosition = otherSide
	a0.Orientation = Vector3.new(0, 0, 90)
	targetHinge.CFrame = a0.WorldCFrame
	a1.CFrame = CFrame.new()
	
	hinge.Attachment0 = a0
	hinge.Attachment1 = a1
	
	local AlignOrientation = Instance.new("AlignOrientation", self.instance)
	AlignOrientation.Attachment0 = a0
	AlignOrientation.Attachment1 = a1
	AlignOrientation.RigidityEnabled = true
	
	a0 = Instance.new("Attachment", hitbox2)
	a1 = Instance.new("Attachment", targetHinge2)
	local a2 = Instance.new("Attachment", hitbox)
	
	hinge2.Attachment0 = a0
	hinge2.Attachment1 = a2

	a0.WorldPosition = avg
	a0.Orientation = Vector3.new(0, 0, 90)
	targetHinge2.CFrame = a0.WorldCFrame
	a1.CFrame = CFrame.new()
	a2.WorldCFrame = a0.WorldCFrame

	local AlignOrientation2 = Instance.new("AlignOrientation", self.instance.Door)
	AlignOrientation2.Attachment0 = a0
	AlignOrientation2.Attachment1 = a1
	AlignOrientation2.RigidityEnabled = true
	
	self.baseCF1 = targetHinge.CFrame
	self.baseCF2 = targetHinge2.CFrame
	
	self.maxDist = self.L1 + self.L2
	self.minDist = math.abs(self.L1 - self.L2)
end

function Door._setHandleHeld(self: Class, held: boolean)
	if held and not self._handleHeld then
		self._handleHeld = true
	elseif not held and self._handleHeld then
		self._handleHeld = false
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

function Door.SetDist(self: Class, dist: number)
	self:_updateDist(dist)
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
	self.instance.TargetHinge:Destroy()
	self.instance.AlignOrientation:Destroy()
	self.instance.Hitbox:Destroy()
	self.instance.Door.TargetHinge:Destroy()
	self.instance.Door.AlignOrientation:Destroy()
	self.instance.Door.Hitbox:Destroy()
end

return Door :: Component