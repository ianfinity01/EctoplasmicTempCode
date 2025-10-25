--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Quota = require(ServerScriptService.Classes.Util.Quota)
local Knit = require(ReplicatedStorage.Packages.Knit)
local Places = require(ReplicatedStorage.Data.Places)

-- CONSTANTS


-- SERVICEDEF
local QuotaService = {
	Name = "QuotaService",
	Client = {

	},
	Config = {
		PlayerQuotas = if game.PlaceId == Places.Appartment then {
			[Enums.PlayerQuota.MemoryPrepareServer] = 4,
			[Enums.PlayerQuota.MemoryQueue] = 10,
			[Enums.PlayerQuota.MemoryMatchmaking] = 65,
			[Enums.PlayerQuota.MemoryStatus] = 10,
			[Enums.PlayerQuota.GetDataManagement] = 9,
			[Enums.PlayerQuota.SetDataManagement] = 9
		} elseif game.PlaceId == Places.Title then {
			[Enums.PlayerQuota.GetDataManagement] = 8,
			[Enums.PlayerQuota.SetDataManagement] = 8
		}
		elseif game.PlaceId == Places.Round then {
			[Enums.PlayerQuota.GetDataManagement] = 9,
			[Enums.PlayerQuota.SetDataManagement] = 9,
			[Enums.PlayerQuota.MemoryStatus] = 10,
			[Enums.PlayerQuota.MemoryPrepareServer] = 4,
		} else {
			
		},
		ServerQuotas = if game.PlaceId == Places.Appartment then {
			[Enums.ServerQuota.GetFloorStatus] = 5,
			[Enums.ServerQuota.SetFloorStatus] = 5,
			[Enums.ServerQuota.GetPurchases] = 15,
			[Enums.ServerQuota.UpdatePurchasesCombined] = 15,
			[Enums.ServerQuota.MemoryMatchmaking] = 30,
			[Enums.ServerQuota.FloorMemory] = 10
		} elseif game.PlaceId == Places.Title then {
			[Enums.ServerQuota.GetFloorStatus] = 8,
			[Enums.ServerQuota.SetFloorStatus] = 8,
			[Enums.ServerQuota.FloorMemory] = 20
		}
		elseif game.PlaceId == Places.Round then {
			[Enums.ServerQuota.UpdatePurchasesCombined] = 15,
			[Enums.ServerQuota.MemoryRoundStatus] = 10,
		} else {

		},
		Expiration = 65
	},
	ServerQuotas = {},
	PlayerQuotas = {},
	PlayerCaches = {}
}

-- TYPEDEF
export type Service = typeof(QuotaService)

--[[
Parameters: Player (the player who joined)
Handles player join
]]
function QuotaService.HandlePlayer(self: Service, player: Player)
	if self.PlayerQuotas[player] then
		return
	end
	
	if self.PlayerCaches[player.UserId] then
		-- recently left and their quota usage hasn't exired yet
		self.PlayerQuotas[player] = self.PlayerCaches[player.UserId]
		self.PlayerCaches[player.UserId] = nil
		
		return
	end
	
	-- create new quotas for the player
	local quotas = {}
	
	for enum, max in self.Config.PlayerQuotas do
		quotas[enum] = Quota.new(max, self.Config.Expiration)
	end
	
	self.PlayerQuotas[player] = quotas
end

--[[
Parameters: Player (the player who left)
Handles player leave
]]
function QuotaService.HandleRemovePlayer(self: Service, player: Player)
	task.wait()
	-- cache incase they rejoin soon, that way they don't reset thier quota by rejoining
	self.PlayerCaches[player.UserId] = {
		quotas = self.PlayerQuotas[player],
		expiration = tick() + self.Config.Expiration
	}
	self.PlayerQuotas[player] = nil
end

--[[
Expires player cached data if the expiration tick has passed
]]
function QuotaService._expireCacheStep(self: Service)
	for id, cache in self.PlayerCaches do
		if cache.expiration < tick() then
			continue
		end

		self.PlayerCaches[id] = nil
	end
end

function QuotaService.KnitStart(self: Service)
	for _, player in Players:GetPlayers() do
		self:HandlePlayer(player)
	end
	Players.PlayerAdded:Connect(function(player)
		self:HandlePlayer(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self:HandleRemovePlayer(player)
	end)
	
	-- handle cache expiration
	task.spawn(function()
		while task.wait(1) do
			self:_expireCacheStep()
		end
	end)
end

function QuotaService.GetPlayerQuota(self: Service, player: Player, quotaType: Enums.PlayerQuota): Quota.Class
	if not self.PlayerQuotas[player] then
		self:HandlePlayer(player)
	end
	
	return self.PlayerQuotas[player][quotaType]
end

function QuotaService.GetServerQuota(self: Service, quotaType: Enums.ServerQuota): Quota.Class
	return self.ServerQuotas[quotaType]
end

for enum, max in QuotaService.Config.ServerQuotas :: {[Enums.ServerQuota]: number} do
	QuotaService.ServerQuotas[enum] = Quota.new(max, QuotaService.Config.Expiration)
end

return QuotaService