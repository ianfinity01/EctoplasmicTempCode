--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

local LockManager = {}
LockManager.__index = LockManager

setmetatable(LockManager, ParentClass)

local Lock = {}
Lock.__index = Lock

setmetatable(Lock, ParentClass)

LockManager.Lock = Lock

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_locks: {[Lock]: boolean},
	_numLocks: number
}, LockManager)) & ParentClass.Class

export type Lock = typeof(setmetatable({}::{
	_manager: Class,
	_blockToggling: boolean
}, Lock)) & ParentClass.Class

function LockManager.new(): Class
	local self = setmetatable({}, LockManager) :: Class
	self:_init()
	
	return self
end

function LockManager._init(self: Class)
	ParentClass._init(self)
	
	self._locks = {}
	self._numLocks = 0
end

function LockManager.IsLocked(self: Class)
	return self._numLocks > 0
end

LockManager.Get = LockManager.IsLocked

function LockManager.AddLock(self: Class, enabled: boolean?, blockToggling: boolean?): Lock
	local lock = setmetatable({}, self.Lock) :: Lock
	lock:_init(self, not not blockToggling)
	
	self._locks[lock] = if enabled == nil then true else not not enabled
	
	if self._locks[lock] then
		local old = self._numLocks
		self._numLocks += 1
		self:_change()
	end
	
	return lock
end

function LockManager._change(self: Class)
end

function Lock._init(self: Lock, manager: Class, blockToggling: boolean)
	ParentClass._init(self)
	
	self._manager = manager
	self._blockToggling = blockToggling
end

function Lock.GetManager(self: Lock): Class
	return self._manager
end

function Lock.IsEnabled(self: Lock): boolean
	return not not self._manager._locks[self]
end

function Lock.SetEnabled(self: Lock, enabled: boolean)
	if self._blockToggling then
		error("Attempt to toggle enabled state of a lock with blockToggling on!")
	end
	
	if self._manager._locks[self] == nil or self:IsEnabled() == enabled then
		return
	end

	local old = self._manager._numLocks

	self._manager._locks[self] = enabled

	if enabled then
		self._manager._numLocks += 1
	elseif not enabled then
		self._manager._numLocks -= 1
	end
	self._manager:_change()
end

function Lock.Remove(self: Lock)
	local wasEnabled = self:IsEnabled()
	
	self._manager._locks[self] = nil
	
	if wasEnabled then
		local old = self._manager._numLocks
		self._manager._numLocks -= 1
	end
	
	self._manager:_change()
end

return LockManager