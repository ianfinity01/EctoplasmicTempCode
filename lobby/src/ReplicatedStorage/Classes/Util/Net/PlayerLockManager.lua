--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService("RunService")

-- CLASSES
local LockManager = require(ReplicatedStorage.Classes.Util.LockManager)
local ParentClass = require(ReplicatedStorage.Classes.Util.Net.ReplicatedLockManager)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ReplicatedValue = require(ReplicatedStorage.Classes.Util.Net.ReplicatedValue)
local CTSReplicatedValue = require(ReplicatedStorage.Classes.Util.Net.CTSReplicatedValue)

local LockManager = {}
LockManager.__index = LockManager

setmetatable(LockManager, ParentClass)

local Lock = {}
Lock.__index = Lock

setmetatable(Lock, ParentClass.Lock)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_ctsReplicatedValue: CTSReplicatedValue.Class<boolean>,
	_clientChangeConn: EventEmitter.Connection?,
	_player: Player
}, LockManager)) & ParentClass.Class

export type Lock = typeof(setmetatable({}::{
	_manager: Class
}, Lock)) & ParentClass.Lock

LockManager.Lock = Lock

function LockManager.new(uuid: string, player: Player, serverValue: boolean?): Class
	local self = setmetatable({}, LockManager) :: Class
	self:_init(uuid, player, serverValue)
	
	return self
end

function LockManager._init(self: Class, uuid: string, player: Player, replicatedValue: boolean?)
	if RunService:IsClient() then
		self._ctsReplicatedValue = CTSReplicatedValue.new(uuid, player, false)
	else
		self._ctsReplicatedValue = CTSReplicatedValue.new(uuid, player, replicatedValue or false, replicatedValue == nil)
	end
	
	self._player = player
	
	ParentClass._init(self, uuid, if RunService:IsClient() then replicatedValue else nil)
	
	if RunService:IsServer() then
		self._clientChangeConn = self._ctsReplicatedValue.changed:Connect(function()
			self:_change()
		end)
	end
	
	self._lastLocked = self:IsLocked()
end

function LockManager.AddLock(self: Class, enabled: boolean?, blockToggling: boolean?): Lock
	return ParentClass.AddLock(self, enabled, blockToggling) :: Lock
end

function LockManager.Destroy(self: Class)
	ParentClass.Destroy(self)
	self._ctsReplicatedValue:Destroy()
	
	if self._clientChangeConn then
		self._clientChangeConn:Disconnect()
		self._clientChangeConn = nil
	end
end

function LockManager.IsLocked(self: Class)
	return ParentClass.IsLocked(self) or (if RunService:IsClient() then self._replicatedValue:Get() else self._ctsReplicatedValue:Get())
end

LockManager.Get = LockManager.IsLocked

function LockManager._change(self: Class)
	ParentClass._change(self)
	
	if RunService:IsClient() then
		self._ctsReplicatedValue:Set(LockManager.IsLocked(self))
	end
end

function Lock._init(self: Lock, manager: Class, blockToggling: boolean)
	ParentClass.Lock._init(self, manager, blockToggling)
end

return LockManager