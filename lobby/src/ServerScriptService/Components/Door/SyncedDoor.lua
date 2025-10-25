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
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

local Door = {}
Door.__index = Door
Door.Config = {
}

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(Door, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	uuid: string,
	user: SyncedValue.Class<number?>,
	angle: SyncedValue.Class<number>,
	instance: Door,
	maxAngle: number,
	baseAngle: number,
	_angleConn: EventEmitter.Connection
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
	ServerHitbox: BasePart,
	ServerHinge: BasePart
}

function Door.new(instance: Instance) : Class
	local self = setmetatable({}, Door) :: Class
	self:_init(instance)

	return self
end

function Door._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)

	self.maxAngle = self.instance:GetAttribute("MaxAngle") or 90
	
	self.uuid = self.instance:GetAttribute("UUID") or HTTPService:GenerateGUID(false)
	self.instance:SetAttribute("UUID", self.uuid)
	
	self.user = SyncedValue.new(self.uuid.."_user", nil :: number?, function(val, plr: Player, user: number?)
		if user == plr.UserId or (not user and val:Get() == plr.UserId) then
			return true, user
		else
			return false
		end
	end)
	self.angle = SyncedValue.new(self.uuid.."_angle", 0, function(val, plr: Player, angle: number)
		return
			typeof(angle) == "number" and self.user:Get() == plr.UserId,
			math.clamp(angle, math.min(0, self.maxAngle), math.max(0, self.maxAngle))
	end)

	self:_setup()

	self.baseAngle = self.instance.ServerHinge.Orientation.Y

	self._angleConn = self.angle.changed:Connect(function()
		self:_updateAngle()
	end)
	self:_updateAngle()
end

function Door._updateAngle(self: Class)
	local oldOrientation = self.instance.ServerHinge.Orientation
	self.instance.ServerHinge.CFrame = CFrame.new(self.instance.Main.Pivot.WorldOrientation) * CFrame.Angles(math.rad(oldOrientation.X), math.rad(self.baseAngle + self.angle:Get()), math.rad(oldOrientation.Z))
end

function Door._setup(self: Class)
	local hitbox: BasePart = Instance.new("Part")
	hitbox.Name = "ServerHitbox"
	hitbox.Parent = self.instance
	hitbox.CanCollide = false
	hitbox.CanQuery = true
	hitbox.CanTouch = true
	hitbox.Anchored = false
	hitbox.CastShadow = false
	hitbox.Transparency = 1
	hitbox.CollisionGroup = "ServerDoorHitbox"
	hitbox.CFrame = self.instance.Main.CFrame
	hitbox.Size = self.instance.Main.Size

	local hinge = Instance.new("Part", self.instance)
	hinge.Name = "ServerHinge"
	hinge.CanCollide = false
	hinge.CanQuery = false
	hinge.CanTouch = false
	hinge.Anchored = true
	hinge.CastShadow = false
	hinge.Transparency = 1
	hinge.CFrame = self.instance.Main.Pivot.WorldCFrame
	hinge.Size = Vector3.new(0.1, 0.1, 0.1)

	Weld(hinge, hitbox)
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

	self.angle:Destroy()
	self.user:Destroy()
	self._angleConn:Disconnect()
	self.instance.ServerHinge:Destroy()
	self.instance.ServerHitbox:Destroy()
end

return Door :: Component