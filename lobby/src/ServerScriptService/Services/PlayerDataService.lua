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
local PlayerData = require(ReplicatedStorage.Classes.Data.PlayerData)
local Quota = require(ServerScriptService.Classes.Util.Quota)

-- CONSTANTS
local PlayerDataDatastore = DatastoreService:GetDataStore("PlayerDataDatastore")

-- SERVICE DEF
local PlayerDataService = {
	Name = "PlayerDataService",
	Client = {
		DataChanged = Knit.CreateSignal()
	},
	SaveReservations = {}
}

-- TYPEDEF
export type Service = typeof(PlayerDataService)


function PlayerDataService.FixKeys(self: Service, rawData): PlayerData.Serialization
	local fixed = {}
	
	for key, val in rawData do
		fixed[tonumber(key) or key] = val
	end
	
	return fixed
end

function PlayerDataService._loadPlayerData(self: Service, player: Player)
	local getQuota = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.GetDataManagement)
	local setQuota = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.SetDataManagement)
	
	local loadReservation
	local s, e = pcall(function()
		loadReservation = getQuota:Reserve(1)
		local setReservation = setQuota:Reserve(1)
		
		self.SaveReservations[player] = setReservation
	end)
	
	if not s then
		player:Kick("Err: Not enough datastore quota remaining to load/save your data, please wait a bit before rejoining.")
		warn(`ERROR RESERVING QUOTA TO LOAD {player.Name}'s DATA:\n{e}`)
	end
	
	local data
	local s, e = pcall(function()
		data = PlayerDataDatastore:GetAsync(player.UserId)
	end)
	
	if not s then
		player:Kick("Err: Failed to retrieve your data, roblox servers may be experiencing trouble. Please try again later.")
		warn(`ERROR LOADING {player.Name}'s DATA:\n{e}`)
	end
	
	data = self:FixKeys(data or {})
	local playerData = PlayerData.new(player, data)
	playerData.changed:Connect(function()
		self.Client.DataChanged:Fire(player, playerData:Serialize())
	end)
end

function PlayerDataService.Client:GetData(player)
	local playerData = PlayerData.GetPlayerDataOrWait(player)
	return playerData:Serialize()
end

function PlayerDataService.SavePlayer(self: Service, player: Player, reservation: Quota.Reservation?)
	local setQuota = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.SetDataManagement)
	
	local res: Quota.Reservation
	if reservation then
		res = reservation
	else
		res = setQuota:Reserve(1)
	end
	
	local playerData = PlayerData.GetPlayerData(player)

	if not playerData or not playerData.dirty then
		return
	end

	local s, e = pcall(function()
		PlayerDataDatastore:SetAsync(player.UserId, playerData:Serialize())
	end)

	if not s then
		warn(`ERROR SAVING {player.Name}'s DATA:\n{e}`)
	end
	
	setQuota:FulfillReservation(res, 1)
end

function PlayerDataService._savePlayerData(self: Service, player: Player)
	local reservation = self.SaveReservations[player]
	
	if not reservation then
		warn(`Player {player.Name} had no reservation on leaving, did not save`)
		return
	end
	
	self:SavePlayer(player, reservation)
	
	local playerData = PlayerData.GetPlayerData(player)
	if playerData then
		playerData:Destroy()
	end
end

function PlayerDataService.KnitStart(self: Service)	
	for _, player in Players:GetPlayers() do
		self:_loadPlayerData(player)
	end
	Players.PlayerAdded:Connect(function(player)
		self:_loadPlayerData(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self:_savePlayerData(player)
	end)
end

return PlayerDataService