--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Util.LockManagerLite)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

local LockManager = {}
LockManager.__index = LockManager

setmetatable(LockManager, ParentClass)

local Lock = {}
Lock.__index = Lock

setmetatable(Lock, ParentClass.Lock)

LockManager.Lock = Lock

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_lastLocked: boolean,
	changed: EventEmitter.Class<boolean>
}, LockManager)) & ParentClass.Class

export type Lock = typeof(setmetatable({}::{
	_manager: Class
}, Lock)) & ParentClass.Lock

function LockManager.new(): Class
	local self = setmetatable({}, LockManager) :: Class
	self:_init()

	return self
end

function LockManager._init(self: Class)
	ParentClass._init(self)

	self._lastLocked = false
	self.changed = EventEmitter.new()
end

function LockManager.Destroy(self: Class)
	self.changed:Destroy()
end

function LockManager.AddLock(self: Class, enabled: boolean?, blockToggling: boolean?): Lock
	return ParentClass.AddLock(self, enabled, blockToggling) :: Lock
end

function LockManager._change(self: Class)
	ParentClass._change(self)

	if self:IsLocked() ~= self._lastLocked then
		self._lastLocked = self:IsLocked()
		self.changed:Fire(self._lastLocked)
	end

end

function Lock._init(self: Lock, manager: Class, blockToggling: boolean)
	ParentClass.Lock._init(self, manager, blockToggling)
end

return LockManager