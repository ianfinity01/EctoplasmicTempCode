--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local Settings = require(ReplicatedStorage.Classes.Data.Settings)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONSTANTS
local player = Players.LocalPlayer

-- INITIALIZATION
local data = nil

-- CONTROLLER DEF
local SettingsController = {
	Name = "SettingsController",
	HasLoaded = false,
	Loaded = EventEmitter.new() :: EventEmitter.Class<>
}

-- TYPE DEF
export type Controller = typeof(SettingsController)

function SettingsController.GetSettings(self: Controller): Settings.Class
	if not self.HasLoaded then
		self.Loaded:Wait()
	end
	return data
end

function SettingsController.FixKeys(self: Controller, rawSerialized: Settings.Serialization)
	local fixed = {}
	
	for key, value in rawSerialized do
		fixed[tonumber(key) or key] = value
	end
	
	return fixed
end

function SettingsController.KnitInit(self: Controller)
	task.spawn(function()
		self:_loadSettings()
	end)
end

function SettingsController.KnitStart(self: Controller)
	
end

function SettingsController._onLoaded(self: Controller)
	local SettingsService = Knit.GetService("SettingsService")
	
	SettingsService.SettingsUpdated:Connect(function(serialized)
		serialized = self:FixKeys(serialized)
		data:LoadData(serialized)
	end)

	SettingsService.SettingsEdited:Connect(function(key, value)
		data:Edit(key, value, true)
	end)
end

function SettingsController._loadSettings(self: Controller)
	local SettingsService = Knit.GetService("SettingsService")
	
	local serialized = self:FixKeys(SettingsService:GetSettings():expect())
	data = Settings.new(player, serialized)

	data.edited:Connect(function(key, value, server)
		if server then
			return
		end

		SettingsService:Edit(key, value)
	end)

	self.HasLoaded = true
	self.Loaded:Emit()
	self.Loaded:Destroy()

	self:_onLoaded()
end

return SettingsController