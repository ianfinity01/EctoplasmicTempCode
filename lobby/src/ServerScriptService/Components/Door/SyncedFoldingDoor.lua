--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HTTPService = game:GetService("HttpService")
local Players = game:GetService("Players")

-- CONSTANTS

-- MODULES
local Weld = require(ReplicatedStorage.Modules.Weld)

-- CLASSES
local SyncedValue = require(ReplicatedStorage.Classes.Util.Net.SyncedValue)

local Door = {}
Door.__index = Door
Door.Config = {
}

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(Door, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	uuid: string,
	direction: boolean,
	user: SyncedValue.Class<number?>,
	dist: SyncedValue.Class<number>,
	instance: Door,
	baseAngle: number,
	_distConn: RBXScriptConnection,
	maxDist: number,
	minDist: number,
	L1: number,
	L2: number,
	baseCF1: CFrame,
	baseCF2: CFrame,
	hb1Rel1: CFrame,
	hb1Rel2: Vector3,
	hb2Rel2: CFrame
}, Door)) & ParentComponent.Class
export type Component = typeof(Door) & ParentComponent.Component

type Door = BasePart & {
	ServerHitbox: Part,
	ServerTargetHinge: Part,
	Door: BasePart & {
		ServerHitbox: Part,
		ServerTargetHinge: Part
	}
}


function Door.new(instance: Instance) : Class
	local self = setmetatable({}, Door) :: Class
	self:_init(instance)

	return self
end

function Door._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)

	self:_setup()
	
	self.direction = not not instance:GetAttribute("Direction")
	
	self.uuid = self.instance:GetAttribute("UUID") or HTTPService:GenerateGUID(false)
	self.instance:SetAttribute("UUID", self.uuid)
	
	self.user = SyncedValue.new(self.uuid.."_user", nil :: number?, function(val, plr: Player, user: number?)
		if user == plr.UserId or (not user and val:Get() == plr.UserId) then
			return true, user
		else
			return false
		end
	end)
	self.dist = SyncedValue.new(self.uuid.."_dist", self.maxDist, function(val, plr: Player, angle: number)
		return
			typeof(angle) == "number" and self.user:Get() == plr.UserId,
			math.clamp(angle, self.minDist, self.maxDist)
	end)

	self._distConn = self.dist.changed:Connect(function()
		self:_updateDist()
	end)
	self:_updateDist()
end

function Door._updateDist(self: Class)
	local dist = self.dist:Get()
	
	local a1 = math.min(math.acos(
		(dist*dist + self.L1*self.L1 - self.L2*self.L2)/(2*dist*self.L1)
		), math.rad(90))
	local a2 = (math.asin(math.sin(a1)*self.L1/self.L2))

	if a1 ~= a1 or a2 ~= a2 then
		a1, a2 = math.rad(90), math.rad(90)
	end
	
	self.instance.ServerTargetHinge.CFrame = self.baseCF1 * CFrame.Angles((self.direction and 1 or -1) * a1, 0, 0)
	self.instance.ServerHitbox.CFrame = self.instance.ServerTargetHinge.CFrame:ToWorldSpace(self.hb1Rel1)
	
	self.instance.Door.ServerTargetHinge.CFrame = self.baseCF2.Rotation * CFrame.Angles((self.direction and -1 or 1) * a2, 0, 0)
		+ self.instance.ServerHitbox.CFrame:PointToWorldSpace(self.hb1Rel2)
	self.instance.Door.ServerHitbox.CFrame = self.instance.Door.ServerTargetHinge.CFrame:ToWorldSpace(self.hb2Rel2)
end

function Door._setup(self: Class)
	self.L1 = self.instance.Size.X
	self.L2 = self.instance.Door.Size.X
	
	self.minDist = math.abs(self.L1 - self.L2)
	self.maxDist = self.L1 + self.L2
	
	local hitbox: BasePart = Instance.new("Part")
	hitbox.Name = "ServerHitbox"
	hitbox.Parent = self.instance
	hitbox.CanCollide = true
	hitbox.CanQuery = true
	hitbox.CanTouch = true
	hitbox.Anchored = true
	hitbox.CastShadow = false
	hitbox.Transparency = 1
	hitbox.CollisionGroup = "ServerDoorHitbox"
	hitbox.CFrame = self.instance.CFrame
	hitbox.Size = self.instance.Size

	local hitbox2: BasePart = hitbox:Clone()
	hitbox2.Parent = self.instance.Door
	hitbox2.CFrame = self.instance.Door.CFrame
	hitbox2.Size = self.instance.Door.Size

	local targetHinge = Instance.new("Part")
	targetHinge.Name = "ServerTargetHinge"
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

	local relAvg = self.instance.CFrame:PointToObjectSpace(avg)
	relAvg *= Vector3.new(-1, 1, -1)
	local otherSide = self.instance.CFrame:PointToWorldSpace(relAvg)
	relAvg *= Vector3.new(-1, 1, 1)
	local sameSide = self.instance.CFrame:PointToWorldSpace(relAvg)

	a0.WorldPosition = otherSide
	a0.Orientation = Vector3.new(0, 0, 90)
	targetHinge.CFrame = a0.WorldCFrame

	a0.Parent = hitbox2

	a0.WorldPosition = avg
	a0.Orientation = Vector3.new(0, 0, 90)
	targetHinge2.CFrame = a0.WorldCFrame
	
	a0:Destroy()

	self.baseCF1 = targetHinge.CFrame
	self.baseCF2 = targetHinge2.CFrame
	
	self.hb1Rel1 = targetHinge.CFrame:ToObjectSpace(hitbox.CFrame)
	self.hb1Rel2 = hitbox.CFrame:PointToObjectSpace(targetHinge2.Position)
	self.hb2Rel2 = targetHinge2.CFrame:ToObjectSpace(hitbox2.CFrame)
end

function Door.IsLocked(self: Class)
	return self.user:IsLocked()
end

function Door.Lock(self: Class)
	self.user:Set(nil)
	self.user:SetLocked(true)
end

function Door.Unlock(self: Class)
	self.user:SetLocked(false)
end

function Door.Destroy(self: Class)
	ParentComponent.Destroy(self)

	self.dist:Destroy()
	self.user:Destroy()
	self._distConn:Disconnect()
	self.instance.ServerTargetHinge:Destroy()
	self.instance.ServerHitbox:Destroy()
	self.instance.Door.ServerTargetHinge:Destroy()
	self.instance.Door.ServerHitbox:Destroy()
end

return Door :: Component