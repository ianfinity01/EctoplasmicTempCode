--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local HTTPService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONSTANTS
local Retrieve = script.RetrieveValue
local Changed = script.ValueChanged

local ReplicatedValue = {}
ReplicatedValue.__index = ReplicatedValue

setmetatable(ReplicatedValue, ParentClass)

-- TYPE DEF
export type Class<T> = typeof(setmetatable({}::{
	_value: T,
	_uuid: string,
	changed: EventEmitter.Class<T>
}, ReplicatedValue)) & ParentClass.Class

ReplicatedValue._values = {} :: {[string]: Class<any>}

local function isClient(): boolean
	return RunService:IsClient()
end

function ReplicatedValue.new<T>(uuid: string?, defaultValue: T, retrieve: boolean?): Class<T>
	local self = setmetatable({}, ReplicatedValue) :: Class<T>
	self:_init(uuid, defaultValue, retrieve)

	return self
end

function ReplicatedValue._init<T>(self: Class<T>, uuid: string?, defaultValue: T, retrieve: boolean?)
	ParentClass._init(self)

	self._uuid = uuid or HTTPService:GenerateGUID(false)
	if (retrieve and isClient()) then
		local s, r = Retrieve:InvokeServer(uuid)
		self._value = if s then r else defaultValue
	else
		self._value = defaultValue
	end
	self.changed = EventEmitter.new()

	ReplicatedValue._values[self._uuid] = self
end

function ReplicatedValue.Set<T>(self: Class<T>, value: T)
	if isClient() then
		error("Set can only be called on the server for a ReplicatedValue.")
	end

	if self._value == value and typeof(value) ~= "table" then
		return
	end

	local old = self._value
	self._value = value
	if value ~= old then
		self.changed:Fire(value, old)
	end
	Changed:FireAllClients(self._uuid, value)
end

function ReplicatedValue.Get<T>(self: Class<T>): T
	return self._value
end

function ReplicatedValue.Destroy<T>(self: Class<T>)
	self.changed:Destroy()

	if ReplicatedValue._values[self._uuid] == self then
		ReplicatedValue._values[self._uuid] = nil
	end
end

function ReplicatedValue.GetValueFromUUID(uuid: string): Class<any>?
	return ReplicatedValue._values[uuid]
end

if isClient() then
	Changed.OnClientEvent:Connect(function(uuid: string, newValue: any)
		local val = ReplicatedValue.GetValueFromUUID(uuid)

		if not val then
			return
		end

		local old = val._value
		val._value = newValue
		if newValue ~= old then
			val.changed:Fire(newValue, old)
		end
	end)
else
	Retrieve.OnServerInvoke = function(plr: Player, uuid: string)
		local obj = ReplicatedValue.GetValueFromUUID(uuid)

		if not obj then
			return false, nil
		end

		return true, obj:Get()
	end
end

return ReplicatedValue