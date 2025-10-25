--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService("RunService")

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Util.LockManager)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ReplicatedValue = require(ReplicatedStorage.Classes.Util.Net.ReplicatedValue)

local LockManager = {}
LockManager.__index = LockManager

setmetatable(LockManager, ParentClass)

local Lock = {}
Lock.__index = Lock

setmetatable(Lock, ParentClass.Lock)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_replicatedValue: ReplicatedValue.Class<boolean>,
	_serverChangeConn: EventEmitter.Connection?
}, LockManager)) & ParentClass.Class

export type Lock = typeof(setmetatable({}::{
	_manager: Class
}, Lock)) & ParentClass.Lock

LockManager.Lock = Lock

function LockManager.new(uuid: string, serverValue: boolean?): Class
	local self = setmetatable({}, LockManager) :: Class
	self:_init(uuid, serverValue)
	
	return self
end

function LockManager._init(self: Class, uuid: string, serverValue: boolean?)
	if serverValue ~= nil and RunService:IsServer() then
		error(`Cannot specify serverValue in the creation of a {script.Name} on the server`)
	end
	
	if RunService:IsServer() then
		self._replicatedValue = ReplicatedValue.new(uuid, false, false)
	else
		self._replicatedValue = ReplicatedValue.new(uuid, serverValue, if serverValue == nil then true else false) :: ReplicatedValue.Class<boolean>
		self._serverChangeConn = self._replicatedValue.changed:Connect(function(new, old)
			self:_change()
		end)
	end
	
	ParentClass._init(self)
	
	self._lastLocked = self:IsLocked()
end

function LockManager.AddLock(self: Class, enabled: boolean?, blockToggling: boolean?): Lock
	return ParentClass.AddLock(self, enabled, blockToggling) :: Lock
end

function LockManager.Destroy(self: Class)
	ParentClass.Destroy(self)
	self._replicatedValue:Destroy()
	
	if self._serverChangeConn then
		self._serverChangeConn:Disconnect()
		self._serverChangeConn = nil
	end
end

function LockManager.IsLocked(self: Class)
	return ParentClass.IsLocked(self) or (RunService:IsClient() and self._replicatedValue:Get())
end

LockManager.Get = LockManager.IsLocked

function LockManager._change(self: Class)
	ParentClass._change(self)
	
	if RunService:IsServer() then
		self._replicatedValue:Set(ParentClass.IsLocked(self))
	end
end

function Lock._init(self: Lock, manager: Class, blockToggling: boolean)
	ParentClass.Lock._init(self, manager, blockToggling)
end

return LockManager