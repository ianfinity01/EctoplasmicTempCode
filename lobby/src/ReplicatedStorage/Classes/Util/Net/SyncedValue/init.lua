--!strict
-- SERVICES
local HTTPService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local PlayerProcesses = require(script.PlayerProcesses)

-- CONSTANTS
local _client = RunService:IsClient()
local _studio = RunService:IsStudio()
local UpdateRemote = script.SyncedValueUpdating
local LockRemote = script.SyncedValueLocking
local RequestStateRemote = script.RequestSyncedValueState
local ReadyRemote = script.Ready

local _retrieveMeta = {_ = "e"}

local SyncedValue = {}
SyncedValue.__index = SyncedValue
SyncedValue.SurpressWarnings = false
SyncedValue.SyncedValuePrepared = EventEmitter.new()
SyncedValue.TestingDelay = _studio and 0 or 0
SyncedValue._serverLocks = {} :: {[string]: boolean}
SyncedValue._readies = {} :: {[Player]: boolean}
SyncedValue.readied = EventEmitter.new()
SyncedValue.ready = not _client

-- TYPEDEF
export type Class<T> = typeof(setmetatable({}::{
	_value: T,
	_serverValue: T,
	_uuid: string,
	_onSet: (Class<T>, Player, T) -> (boolean, T?),
	_isVisible: (Class<T>, Player) -> (boolean),
	_myProcesses: PlayerProcesses.Class,
	_clientLocked: boolean,
	changed: EventEmitter.Class<T, T>,
	clientSetAttempt: EventEmitter.Class<T>,
	serverLockChanged: EventEmitter.Class<boolean>,
	clientLockChanged: EventEmitter.Class<boolean>,
	lockedChanged: EventEmitter.Class<>
}, SyncedValue))

SyncedValue.PreparingUUIDs = {} :: {[string]: Class<any>}
SyncedValue.SyncedValues = {} :: {[string]: Class<any>}

export type Serialized = {
	uuid: string,
	value: any
}

export type RETRIEVE<T> = typeof(setmetatable({}::{_fallbackValue:T}, _retrieveMeta))

function SyncedValue.RETRIEVE<T>(fallbackValue: T): RETRIEVE<T>
	return setmetatable({_fallbackValue = fallbackValue}, _retrieveMeta)
end

--[[
YIELDS IF IT NEEDS TO RETRIEVE THE VALUE OR IF SYNCED VALUES HAVE NOT READIED YET
(Synced values automatically readies itself, it just is not instant)
]]
function SyncedValue.new<T>(uuid: string?, defaultValue: T | RETRIEVE<T>, onSet: (Class<T>, Player, T) -> (boolean, T?)?, isVisible: ((Class<T>, Player) -> (boolean))?): Class<T>
	local self = setmetatable({}, SyncedValue) :: Class<T>
	self:_init(uuid, defaultValue, onSet, isVisible)

	return self
end

function SyncedValue._init<T>(self: Class<T>, uuid: string?, defaultValue: T | RETRIEVE<T>, onSet: (Class<T>, Player, T) -> (boolean, T?)?, isVisible: ((Class<T>, Player) -> (boolean))?)
	assert(uuid or not _client, "UUID must be specified in the creation of a SyncedValue on the client.")
	assert(not (typeof(defaultValue) == "table" and getmetatable(defaultValue) == _retrieveMeta) or _client, "defaultValue cannot be SyncedValue.RETRIEVE in the creation of a SyncedValue on the Server")

	if _studio and typeof(defaultValue) == "table" and getmetatable(defaultValue) ~= _retrieveMeta and not SyncedValue.SurpressWarnings then
		warn("Warning: SyncedValues with tables as their value may have unexpected behavior. Set SyncedValue.SurpressWarnings = true to remove warnings like this. This warning will only show in studio.")
	end

	self._uuid = uuid or HTTPService:GenerateGUID(false)

	-- make sure a synced value with this uuid is not being initialized or already exists
	if SyncedValue.PreparingUUIDs[self._uuid] then
		error("Cannot create synced value with uuid "..self._uuid..", synced value with this uuid is already being prepared.")
	end
	if SyncedValue.SyncedValues[self._uuid] then
		error("Cannot create synced value with uuid "..self._uuid..", synced value with this uuid already exists.")
	end

	-- put it in a dictionary incase the synced value tries to get retrieved while a value is still retrieving
	SyncedValue.PreparingUUIDs[self._uuid] = self

	self._onSet = onSet or function(s: Class<T>, plr: Player, val: T) return true, val end
	self._isVisible = isVisible or function(s: Class<T>, plr: Player) return true end
	self._myProcesses = PlayerProcesses.new()
	self.changed = EventEmitter.new()
	self.clientSetAttempt = EventEmitter.new()
	self.serverLockChanged = EventEmitter.new()
	self.clientLockChanged = EventEmitter.new()
	self.lockedChanged = EventEmitter.new()
	self._clientLocked = false

	-- make sure synced values are ready
	if _client and not SyncedValue.ready then
		SyncedValue.readied:Wait()
	end

	if typeof(defaultValue) == "table" and getmetatable(defaultValue) == _retrieveMeta then 
		local responseUuid, success, val
		
		-- tell the server about the request then get the result
		local s, e = pcall(function()
			responseUuid, success, val = SyncedValue._invokeRemote(RequestStateRemote, self._uuid)
		end)
		
		if not s then
			warn("Error while retrieving SyncedValue state:\n"..e)
		end

		self._value = (s and success) and val or defaultValue._fallbackValue
	else
		self._value = defaultValue :: T
	end
	self._serverValue = self._value

	-- mark the synced value as prepared and fire the event
	SyncedValue.PreparingUUIDs[self._uuid] = nil
	SyncedValue.SyncedValues[self._uuid] = self
	SyncedValue.SyncedValuePrepared:Fire(self._uuid)
	
	if not _client then
		self:Set(self._value, true)
	end
end

function SyncedValue.GetServerPredictedValue<T>(self: Class<T>): T
	return self._serverValue
end

function SyncedValue.IsServerLocked<T>(self: Class<T>): boolean
	return not not SyncedValue._serverLocks[self._uuid]
end

function SyncedValue.IsClientLocked<T>(self: Class<T>): boolean
	if not _client then
		error("IsClientLocked cannot be called on the server")
	end
	return self._clientLocked
end

function SyncedValue.IsLocalLocked<T>(self: Class<T>): boolean
	return if _client then self:IsClientLocked() else self:IsServerLocked()
end

function SyncedValue.IsLocked<T>(self: Class<T>): boolean
	return self:IsServerLocked() or (_client and self._clientLocked)
end

function SyncedValue.SetLocked<T>(self: Class<T>, locked: boolean)
	if _client then
		if self._clientLocked == locked then
			return
		end
		self._clientLocked = locked
		self.lockedChanged:Fire()
		self.clientLockChanged:Fire(locked)
	else
		if self._serverLocks[self._uuid] == locked then
			return
		end
		self._serverLocks[self._uuid] = locked
		self.lockedChanged:Fire()
		self.serverLockChanged:Fire(locked)
		for plr, ready in SyncedValue._readies do
			if not ready then
				continue
			end

			self._fireRemote(LockRemote, plr, self._uuid, locked)
		end
	end
end

function SyncedValue.IsVisibleToPlayer<T>(self: Class<T>, plr: Player): boolean
	local result = false
	local s, e = pcall(function()
		result = self:_isVisible(plr)
	end)

	if not s then
		warn(`Error executing isVisible for SyncedValue {self._uuid}:\n{e}`)
	end

	return result
end

--[[
Parameters: plr (Player), value (T),
Returns: success (boolean), actualSet (T?)
Description: Describes what would happen if the SyncedValue were to be set to value by plr. Does not actually set the value.
	success is false if the change is entirely rejected.
	actualValue is what it would set it to (nil if success was false)
	WILL REJECT THE CHANGE IF THE SYNCEDVALUE IS NOT VISIBLE TO THE PLAYER.
]]
function SyncedValue.HypotheticalSetValue<T>(self: Class<T>, plr: Player, value: T): (boolean, T?)
	if not self:IsVisibleToPlayer(plr) then
		return false, nil
	end

	local success, result = false, nil
	local s, e = pcall(function()
		success, result = self:_onSet(plr, value)
	end)

	if not s then
		warn(`Error executing onSet for SyncedValue {self._uuid}:\n{e}`)
	end

	return success, result
end

function SyncedValue.GetUUID<T>(self: Class<T>): string
	return self._uuid
end

--[[
Parameters: player (Player)
Returns: success (boolean), value (T)
Description: Called when a player tries to retrieve the value of this synced value
]]
function SyncedValue._processGetRequest<T>(self: Class<T>, plr: Player): (boolean, T?)
	if not self:IsVisibleToPlayer(plr) then
		return false
	end

	return true, self._value
end

function SyncedValue.Get<T>(self: Class<T>): T
	return self._value
end

function SyncedValue.Set<T>(self: Class<T>, value: T, updateEvenIfSame: boolean?)
	if _client then
		if self._value == value and not updateEvenIfSame then
			return
		end

		-- thread the longer logic and go back once yielding begins
		task.spawn(function()
			self:SetAndGetResult(value)
		end)
	else
		local oldValue = self._value

		-- update the value
		self._value = value
		self._serverValue = value

		-- notify all players that have access
		local PID = HTTPService:GenerateGUID(false)
		for _, plr in Players:GetPlayers() do
			if not SyncedValue.IsPlayerReady(plr) or not self:IsVisibleToPlayer(plr) then
				continue
			end

			-- mark the player so that their changes are ignored until they recognize this change
			self._myProcesses:Add(plr, PID)
			task.spawn(function()
				SyncedValue._invokeRemote(UpdateRemote, plr, self._uuid, PID, value, false)
				self:_playerRecognized(plr, PID)
			end)
		end

		self.clientSetAttempt:Fire(value)
		if value ~= oldValue then
			self.changed:Fire(value, oldValue)
		end
	end
end

function SyncedValue.SetAndGetResult<T>(self: Class<T>, value: T): (boolean, T?)
	if not _client then
		error(`SetAndGetResult is not available on the server for SyncedValues as changes from the server are always accepted and unchanged.`)
	end

	local success, newValue = self:HypotheticalSetValue(Players.LocalPlayer, value)

	if not success then
		return false, nil
	end

	if self:IsLocked() then
		return false, nil
	end

	local oldValue = self._value

	self._value = newValue :: T

	-- fire appropriate events
	self.clientSetAttempt:Fire(newValue)
	if newValue ~= oldValue then
		self.changed:Fire(newValue, oldValue)
	end

	-- mark this change so that changes from other clients are rejected until this change is recognized
	local PID = HTTPService:GenerateGUID(false)
	self._myProcesses:Add(Players.LocalPlayer, PID)

	-- listen for client changes
	local changed, conn = false, nil
	conn = self.clientSetAttempt:Once(function(val)
		changed = true
	end)
	
	-- notify the server of this change and give a PID so it can respond
	local resultedPID, success, val
	local s, e = pcall(function()
		resultedPID, success, val = SyncedValue._invokeRemote(UpdateRemote, self._uuid, newValue, PID)
	end)

	-- stop listening for client changes
	conn:Disconnect()

	-- un-mark so that changes from other clients are accepted again
	self._myProcesses:Remove(Players.LocalPlayer, PID)

	if s and success then
		self._serverValue = val
		if not changed then
			self._value = val
		end
	else
		if not changed then
			self._value = self._serverValue
		end
	end

	return success, val
end

function SyncedValue._handlePlayerChange<T>(self: Class<T>, plr: Player, value: T): (boolean, T?)
	if _client then
		error(`_handlePlayerChange cannot be called on the client, should only be called on the server whenever a player tries to change the value.`)
	end

	local success, actualValue = self:HypotheticalSetValue(plr, value)

	if not success then
		return false, nil
	end

	if self:IsLocked() then
		return false, nil
	end

	-- reject change if the player hasn't recongized a different change yet
	if self._myProcesses:IsPending(plr) then
		return false, nil
	end

	local oldValue = self._value

	-- update the value
	self._value = actualValue :: T
	self._serverValue = actualValue :: T

	-- notify all other players that have access if the value actually changed
	if actualValue ~= oldValue then
		local PID = HTTPService:GenerateGUID(false)
		for _, otherPlr in Players:GetPlayers() do
			if not SyncedValue.IsPlayerReady(otherPlr) or not self:IsVisibleToPlayer(otherPlr) or plr == otherPlr then
				continue
			end

			task.spawn(function()
				SyncedValue._invokeRemote(UpdateRemote, otherPlr, self._uuid, PID, actualValue, true)
			end)
		end
	end

	self.clientSetAttempt:Fire(actualValue)
	if actualValue ~= oldValue then
		self.changed:Fire(actualValue, oldValue)
	end

	return true, actualValue
end

function SyncedValue._fireRemote(remote: RemoteEvent, ...)
	local params = {...}
	task.spawn(function()
		wait(SyncedValue.TestingDelay)

		if _client then
			remote:FireServer(unpack(params))
		else
			remote:FireClient(unpack(params))
		end
	end)
end

function SyncedValue._invokeRemote(remote: RemoteFunction, ...)
	local params = {...}
	wait(SyncedValue.TestingDelay)

	local result

	local s, e = pcall(function()
		if _client then
			result = {remote:InvokeServer(unpack(params))}
		else
			result = {remote:InvokeClient(unpack(params))}
		end
	end)
	
	wait(SyncedValue.TestingDelay)
	
	if not s then
		error(e)
	end
	
	return unpack(result)
end

function SyncedValue._handleServerChange<T>(self: Class<T>, value: T, fromPlayer: boolean)
	self._serverValue = value

	if fromPlayer and self._myProcesses:IsPending(Players.LocalPlayer) then
		return
	end

	local oldValue = self._value
	self._value = value

	self._myProcesses:Clear(Players.LocalPlayer)

	if oldValue ~= value then
		self.changed:Fire(value, oldValue)
	end
end

function SyncedValue._readyOnServerInvoke(plr: Player)
	if _client then
		error("_readyOnServerEvent can only be called on the server when the ReadyRemote is fired.")
	end
	SyncedValue._readies[plr] = true
	SyncedValue.readied:Fire(plr)
	return SyncedValue._serverLocks
end

function SyncedValue.IsPlayerReady(plr: Player): boolean
	return not not SyncedValue._readies[plr]
end

--[[
Parameters: uuid (string)
Returns: foundSyncedValue (SyncedValue.Class<T>?)
Description: Returns the synced value with the given uuid. Will yield if the synced value is still being created.
]]
function SyncedValue.GetSyncedValue<T>(uuid: string): Class<T>?
	while SyncedValue.PreparingUUIDs[uuid] do
		SyncedValue.SyncedValuePrepared:Wait()
	end
	return SyncedValue.SyncedValues[uuid]
end

function SyncedValue.GetPreparedSyncedValue<T>(uuid: string): Class<T>?
	return SyncedValue.SyncedValues[uuid]
end

function SyncedValue._playerRecognized<T>(self: Class<T>, plr: Player, PID: string)
	self._myProcesses:Remove(plr, PID)
end

function SyncedValue.Destroy<T>(self: Class<T>)
	self.changed:Destroy()
	self.clientSetAttempt:Destroy()
	self.serverLockChanged:Destroy()
	self.clientLockChanged:Destroy()
	self.lockedChanged:Destroy()
	self._myProcesses:Destroy()
	if SyncedValue.PreparingUUIDs[self._uuid] == self then
		SyncedValue.PreparingUUIDs[self._uuid] = nil
		SyncedValue.SyncedValuePrepared:Fire(self._uuid)
	end
	if SyncedValue.SyncedValues[self._uuid] == self then
		SyncedValue.SyncedValues[self._uuid] = nil
	end

	if not _client then
		SyncedValue._serverLocks[self._uuid] = nil

		for plr, ready in SyncedValue._readies do
			if not ready then
				continue
			end

			self._fireRemote(LockRemote, plr, self._uuid, false)
		end
	end
end

function SyncedValue._updateOnClientInvoke(uuid: string, PID: string, value: any, fromPlayer: boolean)
	if not _client then
		error("_updateOnClientEvent can only be called on the client when the UpdateRemote is fired.")
	end

	local syncedValue = SyncedValue.GetPreparedSyncedValue(uuid)
	if syncedValue then
		syncedValue:_handleServerChange(value, fromPlayer)
	end
end

function SyncedValue._requestStateOnServerInvoke(plr: Player, uuid: string)
	if _client then
		error("_requestStateOnServerInvoke can only be called on the server when the RequestStateRemote is fired.")
	end

	local syncedValue = SyncedValue.GetSyncedValue(uuid)

	local success, value
	if syncedValue then
		success, value = syncedValue:_processGetRequest(plr)
	else
		success, value = false, nil
	end

	return uuid, success, value
end

function SyncedValue._updateOnServerInvoke(plr: Player, uuid: string, value: any, PID: string)
	if _client then
		error("_updateOnServerEvent can only be called on the server when the UpdateRemote is fired.")
	end

	local syncedValue = SyncedValue.GetSyncedValue(uuid)

	local success, v
	if syncedValue then
		success, v = syncedValue:_handlePlayerChange(plr, value)
	else
		success, v = false, nil
	end

	return PID, success, v
end

function SyncedValue._lockOnClientEvent(uuid: string, locked: boolean)
	if not _client then
		error("_lockOnClientEvent can only be called on the server when the LockRemote is fired.")
	end

	SyncedValue._serverLocks[uuid] = locked

	local val = SyncedValue.GetPreparedSyncedValue(uuid)
	if val then
		val.lockedChanged:Fire()
		val.serverLockChanged:Fire(locked)
	end
end

function SyncedValue._lockOnServerEvent(plr: Player)
	if _client then
		error("_lockOnServerEvent can only be called on the server when the LockRemote is fired.")
	end
end

function SyncedValue._playerLeft(plr: Player)
	if not _client then
		SyncedValue._readies[plr] = nil
	end
end

if _client then
	UpdateRemote.OnClientInvoke = SyncedValue._updateOnClientInvoke
	LockRemote.OnClientEvent:Connect(SyncedValue._lockOnClientEvent)
else
	UpdateRemote.OnServerInvoke = SyncedValue._updateOnServerInvoke
	RequestStateRemote.OnServerInvoke = SyncedValue._requestStateOnServerInvoke
	ReadyRemote.OnServerInvoke = SyncedValue._readyOnServerInvoke
	LockRemote.OnServerEvent:Connect(SyncedValue._lockOnServerEvent)
end

if _client then
	task.spawn(function()
		local locks = SyncedValue._invokeRemote(ReadyRemote)
		SyncedValue._serverLocks = locks
		SyncedValue.ready = true
		SyncedValue.readied:Fire()
	end)
end

Players.PlayerRemoving:Connect(SyncedValue._playerLeft)

return SyncedValue