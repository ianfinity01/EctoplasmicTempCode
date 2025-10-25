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

local ParentComponent = require(ReplicatedStorage.ClientComponents.Doors.DoorBase)
setmetatable(Door, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	uuid: string,
	user: SyncedValue.Class<number?>,
	angle: SyncedValue.Class<number>,
	_angleConn: RBXScriptConnection,
	_userConn: RBXScriptConnection,
	_lockConn: RBXScriptConnection
}, Door)) & ParentComponent.Class
export type Component = typeof(Door) & ParentComponent.Component

function Door.new(instance: Instance) : Class
	local self = setmetatable({}, Door) :: Class
	self:_init(instance)

	return self
end

function Door._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)

	repeat wait() until self.instance:GetAttribute("UUID")

	self.uuid = self.instance:GetAttribute("UUID")
	self.user = SyncedValue.new(self.uuid.."_user", SyncedValue.RETRIEVE(nil :: number?), function(val, plr: Player, user: number?)
		if user == plr.UserId or (not user and val:Get() == plr.UserId) then
			return true, user
		else
			return false
		end
	end)
	self.angle = SyncedValue.new(self.uuid.."_angle", SyncedValue.RETRIEVE(0), function(val, plr: Player, angle: number)
		return
			typeof(angle) == "number" and self.user:Get() == plr.UserId,
			math.clamp(angle, math.min(0, self.maxAngle), math.max(0, self.maxAngle))
	end)	
	self._angleConn = self.angle.changed:Connect(function(angle: number)
		self:_updateAngle(angle)
	end)
	self._userConn = self.user.changed:Connect(function(user: number?)
		self:_updateUser(user)
	end)
	self._lockConn = self.user.lockedChanged:Connect(function()
		self:_updateLocked()
	end)
	
	self:_updateAngle(self.angle:Get())
	self:_updateUser(self.user:Get())
	self:_updateLocked()
end

function Door._updateLocked(self: Class)
	local locked = self.user:IsLocked()
	if locked then
		self:_lock()
	else
		self:_unlock()
	end
end

function Door.Lock(self: Class)
	if self.user:Get() == player.UserId then
		self.user:Set(nil)
	end
	self.user:SetLocked(true)
end

function Door.Unlock(self: Class)
	self.user:SetLocked(false)
end

function Door._updateUser(self: Class, user: number?)
	self:_setHandleHeld(not not user)
end

function Door.BeginUse(self: Class)
	self.user:Set(player.UserId)
end

function Door.EndUse(self: Class)
	self.user:Set(nil)
end

function Door.SetAngle(self: Class, angle: number)
	self.angle:Set(angle)
end

function Door.IsUsing(self: Class)
	return self.user:Get() == player.UserId
end

function Door.Destroy(self: Class)
	ParentComponent.Destroy(self)
	
	self._lockConn:Disconnect()
	self.angle:Destroy()
	self.user:Destroy()
	self._angleConn:Disconnect()
	self._userConn:Disconnect()
end

return Door :: Component