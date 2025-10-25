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
	triggered: EventEmitter.Class<...any>
}, Remote)) & ParentClass.Class

Remote._remotes = {} :: {[string]: Class}

local function isClient(): boolean
	return RunService:IsClient()
end

function Remote.new(uuid: string?): Class
	local self = setmetatable({}, Remote) :: Class
	self:_init(uuid)

	return self
end

function Remote._init(self: Class, uuid: string?)
	ParentClass._init(self)
	
	self._uuid = uuid or HTTPService:GenerateGUID(false)
	self.triggered = EventEmitter.new()
	
	Remote._remotes[self._uuid] = self
end

function Remote.Fire(self: Class, ...)
	if isClient() then
		Event:FireServer(self._uuid, ...)
	else
		local params = {...}
		local plr = table.remove(params, 1)
		if typeof(plr) ~= "Instance" or not plr:IsA("Player") then
			error("Player must be specified first when firing Remote!")
		end
		Event:FireClient(plr, self._uuid, unpack(params))
	end
end

function Remote.FireAll(self: Class, ...)
	if isClient() then
		error("FireAll should only be called on the server!")
	end
	
	Event:FireAllClients(...)
end

function Remote.Destroy(self: Class)
	self.triggered:Destroy()
	
	if Remote._remotes[self._uuid] == self then
		Remote._remotes[self._uuid] = nil
	end
end

function Remote.GetRemoteFromUUID(uuid: string): Class?
	return Remote._remotes[uuid]
end


if isClient() then
	Event.OnClientEvent:Connect(function(uuid: string, ...)
		local remote = Remote.GetRemoteFromUUID(uuid)
		if not remote then
			return
		end

		remote.triggered:Fire(...)
	end)
else
	Event.OnServerEvent:Connect(function(plr: Player, uuid: string, ...)
		local remote = Remote.GetRemoteFromUUID(uuid)
		if not remote then
			return
		end

		remote.triggered:Fire(plr, ...)
	end)
end

return Remote