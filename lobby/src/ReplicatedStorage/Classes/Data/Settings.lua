--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil = require(ReplicatedStorage.Enums.Util)
local DefaultSettings = require(ReplicatedStorage.Data.DefaultSettings)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ParentClass = require(ReplicatedStorage.BaseClass)

local Settings = {}
Settings.__index = Settings
Settings.playerSettings = {}
Settings.SettingsAdded = EventEmitter.new()
setmetatable(Settings, ParentClass)

export type Class = typeof(setmetatable({}::{
	data: Serialization,
	updated: EventEmitter.Class<>,
	changed: EventEmitter.Class<>,
	player: Player,
	edited: EventEmitter.Class<Enums.SettingsKey, any, boolean>,
	dirty: boolean,
	changeConn: EventEmitter.Connection,
	_unrecognized: {[number]: any}
}, Settings)) & ParentClass.Class
export type Serialization = {
	[Enums.SettingsKey]: any
}

function Settings.new(player: Player, data: Serialization): Class
	local self = setmetatable({}, Settings) :: Class
	self:_init(player, data)
	
	return self
end

function Settings._init(self: Class, player: Player, data: Serialization)
	ParentClass._init(self)

	if Settings.playerSettings[player] then
		error(`Settings already exists for player {player.Name}`)
	end
	
	self.player = player
	self.updated = EventEmitter.new()
	self.changed = EventEmitter.new()
	self.edited = EventEmitter.new()
	self.dirty = false
	
	self:LoadData(data)
	
	self.changeConn = self.changed:Once(function()
		self.dirty = true
	end)
	Settings.playerSettings[player] = self
	Settings.SettingsAdded:Emit(self)
end

function Settings.LoadData(self: Class, data: Serialization)	
	local newDat = {}
	
	for key, dat in pairs(DefaultSettings) do
		local val = dat.Check(data[key])
		
		newDat[key] = val
	end
	
	local unrec = {}
	for k, v in data do
		if not EnumUtil.IsValid(Enums.SettingsKey, k) then
			unrec[k] = v
		end
	end

	self.data = newDat
	self._unrecognized = unrec
	self.updated:Emit()
	self.changed:Emit()
end

--[[
Parameters: Enums.SettingsKey (the setting to change), any (the value to set it to), boolean (whether or not this change was made from the server, nil to use current)
]]
function Settings.Edit(self: Class, key: Enums.SettingsKey, value: any, server: boolean?)
	value = DefaultSettings[key].Check(value)
	if self.data[key] == value and typeof(value) ~= "table" then return end
	
	if server == nil then server = RunService:IsServer() end
	
	self.data[key] = value
	
	self.edited:Emit(key, value, server)
	self.changed:Emit()
end
Settings.Set = Settings.Edit

--[[
Parameters: Enums.SettingsKey (the setting to get)
Returns: any (the setting's value)
]]
function Settings.Get(self: Class, key: Enums.SettingsKey)
	return self.data[key]
end

--[[
Makes it so this settings can no longer be found by GetPlayerSettings or similar and can be garbage collected
]]
function Settings.Destroy(self: Class)
	if Settings.playerSettings[self.player] ~= self then
		return
	end
	
	Settings.playerSettings[self.player] = nil
	self.changed:Destroy()
	self.edited:Destroy()
	self.updated:Destroy()
	self.changeConn:Disconnect()
end


--[[
Returns: SettingsSerialization (a static JSON friendly version of this settings object)
]]
function Settings.Serialize(self: Class): Serialization
	local ret = table.clone(self.data)
	for k, v in self._unrecognized do
		ret[k] = v
	end
	return ret
end

--[[
Parameters: Player (the player to get the settings of)
Returns: Settings? (the player's settings if it has been created yet)
]]
function Settings.GetPlayerSettings(player: Player): Class?
	return Settings.playerSettings[player]
end

--[[
Parameters: Player (the player to get the settings of)
Returns: Settings (the player's settings (will wait until it has been created if it has not been already))
]]
function Settings.GetPlayerSettingsOrWait(player: Player): Class
	while not Settings.GetPlayerSettings(player) do
		Settings.SettingsAdded:Wait()
	end
	
	return Settings.GetPlayerSettings(player) :: Class
end

return Settings