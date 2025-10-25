--!strict
local SyncedValue = {}
SyncedValue.__index = SyncedValue

local http = game:GetService("HttpService")
local rs = game:GetService("RunService")
local replicatedStorage = game:GetService("ReplicatedStorage")

local function isClient()
	return rs:IsClient()
end

local usedUUIDs: {[string]: Class} = {}
local preparingUUIDs: {[string]: Class} = {}
local updateRemote = script:WaitForChild("SyncedValueUpdating")
local lockRemote = script:WaitForChild("SyncedValueLocking")
local getRemote = script:WaitForChild("GetSyncedValueState")
local Emitter = require(script.Parent.EventEmitter)
local Processes = require(script:WaitForChild("PlayerProcesses"))

-- TYPEDEF
export type Class = typeof(setmetatable({}::{
	_uuid: string,
	_value: any,
	_clientLocked: boolean,
	_serverLocked: boolean,
	_serverOnly: boolean,
	_allowedUsers: {Player}?,
	_myProcesses: Processes.Class,
	_onSet: (any) -> (boolean, any),
	changed: Emitter.Class,
	Set: (Class, any) -> ()?
}, SyncedValue))

export type Serialized = {
	uuid: string,
	value: any,
	serverOnly: boolean
}

function SyncedValue.new(defaultValue: any, syncUUID: string, serverOnly: boolean, allowedUsers: {Player}?, onSet: (any) -> (boolean, any)?): Class
	if syncUUID then
		local preexistingObj = preparingUUIDs[syncUUID]
		if preexistingObj then
			repeat wait() until usedUUIDs[syncUUID]
		end
		local existingObj = usedUUIDs[syncUUID]
		if existingObj then
			return existingObj
		end
	end
	
	local self = setmetatable({}, SyncedValue) :: Class
	self:_init(defaultValue, syncUUID, serverOnly, allowedUsers, onSet)
	
	return self
end

function SyncedValue._init(self: Class, defaultValue: any, syncUUID: string, serverOnly: boolean, allowedUsers: {Player}?, onSet: (any) -> (boolean, any)?)
	if not onSet or typeof(onSet) ~= "function" then
		onSet = function(val) return true, val end
	end

	self._uuid = syncUUID or http:GenerateGUID(false)
	self._serverOnly = serverOnly
	self._allowedUsers = allowedUsers
	self._onSet = onSet :: (any) -> (boolean, any)
	
	if defaultValue == nil and isClient() then
		local toSetVal = nil
		local toSetValSet = false

		
		self.Set = function(self: Class, val)
			local canSet, updatedVal = self._onSet(val)
			if not canSet then
				return
			end
			toSetVal = updatedVal
			toSetValSet = true
		end :: (Class, any) -> ()?

		preparingUUIDs[self._uuid] = self

		defaultValue = getRemote:InvokeServer(self._uuid)

		if toSetValSet then
			defaultValue = toSetVal
		end

		preparingUUIDs[self._uuid] = nil
		self.Set = nil
	end

	usedUUIDs[self._uuid] = self
	self._value = defaultValue
	
	if not isClient() then
		self._myProcesses = Processes.new()
	end


	self._clientLocked = false
	self._serverLocked = false

	self.changed = Emitter.new()
	
	if isClient() then
		lockRemote.OnClientEvent:Connect(function(targetUUID: string, locked: boolean)
			if self._uuid ~= targetUUID then return end
			self._serverLocked = locked
		end)
	end
end

function SyncedValue.GetUUID(self: Class) return self._uuid end
function SyncedValue.Get(self: Class) return self._value end
function SyncedValue.GetLocked(self: Class) return self._clientLocked or self._serverLocked end
function SyncedValue.GetServerLocked(self: Class) return self._serverLocked end
if isClient() then
	function SyncedValue.GetClientLocked(self: Class) return self._clientLocked end
end
function SyncedValue.GetServerOnly(self: Class) return self._serverOnly end

if isClient() then
	function SyncedValue.OnInvoke(self: Class, newValue: any): boolean
		local oldValue = self._value
		self._value = newValue
		if oldValue == newValue then
			return true
		end
		self.changed:Emit(newValue, oldValue, true)
		return true
	end
else
	function SyncedValue.OnInvoke(self: Class, plr: Player, newValue: any): (boolean, any)
		if not plr:GetAttribute("_syncedValuesReady") then
			return true, self._value
		end
		if self._serverOnly then
			return true, self._value
		end
		if self._allowedUsers and not table.find(self._allowedUsers, plr) then
			return true, self._value
		end
		if self._myProcesses:NumProcesses(plr) > 0 then return true, self._value end
		local canSet = false
		canSet, newValue = self._onSet(newValue)
		if not canSet then
			return false
		end
		local oldValue = self._value
		self._value = newValue
		if oldValue ~= newValue then
			self.changed:Emit(newValue, oldValue, plr)
		end
		local processId = http:GenerateGUID(false)
		for _, player in pairs(game.Players:GetPlayers()) do
			if player ~= plr then
				self._myProcesses:Add(plr, processId)
				spawn(function()
					local set = updateRemote:InvokeClient(plr, newValue, self._uuid)
					if not set then
						warn("FAILED TO SET VALUE ON SYNCED VALUE "..self._uuid.." FOR PLAYER "..plr.Name.." (value: "..newValue..")")
					end
					self._myProcesses:Remove(plr, processId)
				end)
			end
		end
		return true, self._value
	end
end

function SyncedValue.Set(self: Class, newValue: any)
	if (self:GetLocked()) and isClient() then return end
	if isClient() and self._serverOnly then
		return
	end
	local canSet = false
	canSet, newValue = self._onSet(newValue)
	if not canSet then
		return
	end
	local oldValue = self._value
	self._value = newValue
	if oldValue ~= newValue or typeof(newValue) == "table" then
		self.changed:Emit(newValue, oldValue, true)
		if isClient() then
			spawn(function()
				local hasChanged = false
				local conn = self.changed:Connect(function(new, old, clear)
					if not clear then
						return
					end
					hasChanged = true
				end)
				local recieved, setVal = unpack(updateRemote:InvokeServer(newValue, self._uuid))
				conn:Disconnect()
				local v = self._value
				if not hasChanged then
					if not recieved then
						setVal = oldValue
					end
					if setVal ~= v then
						self._value = setVal
						self.changed:Emit(setVal, v, false)
					end
				end
			end)
		else
			local processId = http:GenerateGUID(false)
			for _, plr in pairs(game.Players:GetPlayers()) do
				self._myProcesses:Add(plr, processId)
				spawn(function()
					local s, er = pcall(function()
						local success = updateRemote:InvokeClient(plr, newValue, self._uuid)
					end)
					if not s and not string.find(er, "must be a child of game.Players") then
						warn(er)
					end
					self._myProcesses:Remove(plr, processId)
				end)
			end
		end
	end
end

function SyncedValue.Lock(self: Class)
	if isClient() then
		if self._serverOnly then return end
		self._clientLocked = true
	else
		self._serverLocked = true
		lockRemote:FireAllClients(self._uuid, true)
	end
end

function SyncedValue.Unlock(self: Class)
	if isClient() then
		if self._serverOnly then return end
		self._clientLocked = false
	else
		self._serverLocked = false
		lockRemote:FireAllClients(self._uuid, false)
	end
end

function SyncedValue.Serialize(self: Class): Serialized
	return {
		value = self._value,
		uuid = self._uuid,
		serverOnly = self._serverOnly
	}
end

if isClient() then
	updateRemote.OnClientInvoke = function(newValue: any, targetUUID: string)
		local preexistingObj = preparingUUIDs[targetUUID] :: Class
		if preexistingObj then
			preexistingObj:Set(newValue) -- dont worry about this warning its fine, linter is stupid
			return true
		end
		local existingObj = usedUUIDs[targetUUID]
		if not existingObj then
			return false
		end
		return existingObj:OnInvoke(newValue)
	end
	
	script:WaitForChild("Ready"):FireServer()
else
	updateRemote.OnServerInvoke = function(plr: Player, newValue: any, targetUUID: string): {any}
		if not plr:GetAttribute("_syncedValuesReady") then
			return {false}
		end
		local preexistingObj = preparingUUIDs[targetUUID]
		if preexistingObj then
			return {false}
		end
		local existingObj = usedUUIDs[targetUUID]
		if not existingObj then
			return {false}
		end
		return {existingObj:OnInvoke(plr, newValue)}
	end
	
	script.Ready.OnServerEvent:Connect(function(plr)
		plr:SetAttribute("_syncedValuesReady", true)
	end)
	
	getRemote.OnServerInvoke = function(plr: Player, targetUUID: string)
		if not plr:GetAttribute("_syncedValuesReady") then
			return
		end
		local preexistingObj = preparingUUIDs[targetUUID]
		if preexistingObj then
			repeat wait() until usedUUIDs[targetUUID] -- Might cause problems??
		end
		local existingObj = usedUUIDs[targetUUID]
		if not existingObj then
			return
		end
		return existingObj:Get()
	end
end

return SyncedValue