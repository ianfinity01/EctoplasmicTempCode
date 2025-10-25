--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local PlayerData = require(ReplicatedStorage.Classes.Data.PlayerData)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONSTANTS
local player = Players.LocalPlayer
local loaded: EventEmitter.Class<> = EventEmitter.new()

-- INITIALIZATION
local hasLoaded = false
local data = nil


-- CONTROLLER DEF
local PlayerDataController = {
	Name = "PlayerDataController"
}

-- TYPE DEF
export type Controller = typeof(PlayerDataController)

function PlayerDataController.GetData(self: Controller): PlayerData.Class
	if not hasLoaded then
		loaded:Wait()
	end
	return data
end

function PlayerDataController.FixKeys(self: Controller, rawSerialized: PlayerData.Serialization)
	local fixed = {}
	
	for key, value in rawSerialized do
		fixed[tonumber(key) or key] = value
	end
	
	return fixed
end

function PlayerDataController.KnitInit(self: Controller)
	task.spawn(function()
		self:_loadData()
	end)
end

function PlayerDataController._loadData(self: Controller)
	local PlayerDataService = Knit.GetService("PlayerDataService")
	local serialized = self:FixKeys(PlayerDataService:GetData():expect())
	data = PlayerData.new(player, serialized)
	hasLoaded = true
	loaded:Emit()
	PlayerDataService.DataChanged:Connect(function(serialized)
		serialized = self:FixKeys(serialized)
		data:LoadData(serialized)
	end)
end

return PlayerDataController