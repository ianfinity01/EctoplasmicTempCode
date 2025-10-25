--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local HTTPService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Promise = require(ReplicatedStorage.Packages.Promise)

-- CONSTANTS
local Event = script.Event

local Remote = {}
Remote.__index = Remote

setmetatable(Remote, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_uuid: string,
	_onInvoke: Callback?
}, Remote)) & ParentClass.Class
type Callback = (...any) -> (...any)

Remote._remotes = {} :: {[string]: Class}

local function isClient(): boolean
	return RunService:IsClient()
end

function Remote.new(uuid: string?, callback: Callback?): Class
	local self = setmetatable({}, Remote) :: Class
	self:_init(uuid, callback)

	return self
end

function Remote._init(self: Class, uuid: string?, callback: Callback?)
	ParentClass._init(self)
	
	self._uuid = uuid or HTTPService:GenerateGUID(false)
	self._onInvoke = callback
	
	Remote._remotes[self._uuid] = self
end

function Remote.SetCallback(self: Class, callback: Callback?)
	self._onInvoke = callback
end

function Remote.HasCallback(self: Class): boolean
	return not not self._onInvoke
end

function Remote._invoke(self: Class, ...: any): ...any
	if not self._onInvoke then
		error("No callback set for RemoteFunction uuid "..self._uuid.."!")
	end
	
	return self._onInvoke(...)
end

function Remote.Fire(self: Class, ...)
	if isClient() then
		Event:FireServer(self._uuid, ...)
	else
		Event:FireClient(self._uuid, ...)
	end
end

function Remote.Invoke(self: Class, ...)
	local params = {...}
	
	if isClient() then
		return Promise.new(function()
			return Event:InvokeServer(unpack(params))
		end)
	else
		local plr = table.remove(params, 1)
		if typeof(plr) ~= "Instance" or not plr:IsA("Player") then
			error("First parameter of Invoke must be a player on the Server")
		end
		return Promise.new(function()
			return Event:InvokeClient(plr, unpack(params))
		end)
	end
end

function Remote.Destroy(self: Class)
	if Remote._remotes[self._uuid] == self then
		Remote._remotes[self._uuid] = nil
	end
end

function Remote.GetRemoteFromUUID(uuid: string): Class?
	return Remote._remotes[uuid]
end


if isClient() then
	Event.OnClientInvoke = function(uuid: string, ...)
		local remote = Remote.GetRemoteFromUUID(uuid)
		if not remote then
			error("No RemoteFunction created with uuid "..uuid.." to recieve request!")
		end

		return remote:_invoke(...)
	end
else
	Event.OnServerInvoke = function(plr: Player, uuid: string, ...)
		local remote = Remote.GetRemoteFromUUID(uuid)
		if not remote then
			error("No RemoteFunction created with uuid "..uuid.." to recieve request!")
		end

		return remote:_invoke(plr, ...)
	end
end

return Remote