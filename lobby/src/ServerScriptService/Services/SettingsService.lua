--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local DatastoreService = game:GetService("DataStoreService")
local ServerScriptService = game:GetService("ServerScriptService")

local QuotaService = require(ServerScriptService.Services.QuotaService)

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Settings = require(ReplicatedStorage.Classes.Data.Settings)
local Quota = require(ServerScriptService.Classes.Util.Quota)

-- CONSTANTS
local SettingsDatastore = DatastoreService:GetDataStore("SettingsDatastore")

-- SERVICEDEF
local SettingsService = {
	Name = "SettingsService",
	Client = {
		SettingsUpdated = Knit.CreateSignal(),
		SettingsEdited = Knit.CreateSignal()
	},
	SaveReservations = {}
}

-- TYPEDEF
export type Service = typeof(SettingsService)

function SettingsService.FixKeys(self: Service, rawData): Settings.Serialization
	local fixed = {}
	
	for key, val in rawData do
		fixed[tonumber(key) or key] = val
	end
	
	return fixed
end

function SettingsService._loadPlayerSettings(self: Service, player: Player)
	local getQuota = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.GetDataManagement)
	local setQuota = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.SetDataManagement)
	
	local loadReservation
	local s, e = pcall(function()
		loadReservation = getQuota:Reserve(1)
		local setReservation = setQuota:Reserve(1)
		
		self.SaveReservations[player] = setReservation
	end)
	
	if not s then
		player:Kick("Err: Not enough datastore quota remaining to load/save your settings, please wait a bit before rejoining.")
		warn(`ERROR RESERVING QUOTA TO LOAD {player.Name}'s SETTINGS:\n{e}`)
	end
	
	local data
	local s, e = pcall(function()
		data = SettingsDatastore:GetAsync(player.UserId)
	end)
	
	if not s then
		player:Kick("Err: Failed to retrieve your settings, roblox servers may be experiencing trouble. Please try again later.")
		warn(`ERROR LOADING {player.Name}'s DATA:\n{e}`)
	end
	
	data = self:FixKeys(data or {})
	local playerSettings = Settings.new(player, data)
	playerSettings.updated:Connect(function()
		self.Client.SettingsUpdated:Fire(player, playerSettings:Serialize())
	end)
	playerSettings.edited:Connect(function(key, value, server)
		if not server then
			return
		end
		
		self.Client.SettingsEdited:Fire(player, key, value)
	end)
end

function SettingsService.Client:GetSettings(player)
	local playerSettings = Settings.GetPlayerSettingsOrWait(player)
	return playerSettings:Serialize()
end

function SettingsService.SavePlayer(self: Service, player: Player, reservation: Quota.Reservation?)
	local setQuota = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.SetDataManagement)
	
	local res
	local s, e = pcall(function()
		res = reservation or setQuota:Reserve(1)
	end)
	
	if not s then
		warn(`ERROR MAKING RESERVATION TO SAVE {player.Name}'s SETTINGS:\n{e}`)
		return
	end
	
	local playerSettings = Settings.GetPlayerSettings(player)

	if not playerSettings or not playerSettings.dirty then
		return
	end

	s, e = pcall(function()
		print(playerSettings:Serialize())
		SettingsDatastore:SetAsync(player.UserId, playerSettings:Serialize())
	end)

	if not s then
		warn(`ERROR SAVING {player.Name}'s SETTINGS:\n{e}`)
	end
	
	setQuota:FulfillReservation(res, 1)
end

function SettingsService._savePlayerSettings(self: Service, player: Player)
	local reservation = self.SaveReservations[player]
	
	if not reservation then
		warn(`Player {player.Name} had no reservation on leaving, did not save settings`)
		return
	end
	
	self:SavePlayer(player, reservation)
	
	local playerSettings = Settings.GetPlayerSettings(player)
	if playerSettings then
		playerSettings:Destroy()
	end
end

function SettingsService.KnitStart(self: Service)	
	for _, player in Players:GetPlayers() do
		self:_loadPlayerSettings(player)
	end
	Players.PlayerAdded:Connect(function(player)
		self:_loadPlayerSettings(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self:_savePlayerSettings(player)
	end)
end

function SettingsService.Client:Edit(player, key, value)
	local playerSettings = Settings.GetPlayerSettings(player)
	
	if not playerSettings then
		return
	end
	
	playerSettings:Edit(key, value, false)
end

return SettingsService