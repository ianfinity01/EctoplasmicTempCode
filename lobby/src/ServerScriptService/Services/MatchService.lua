--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local MemoryStoreService = game:GetService("MemoryStoreService")
local ServerScriptService = game:GetService("ServerScriptService")
local TeleportService = game:GetService("TeleportService")
local MarketplaceService = game:GetService("MarketplaceService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)
local Places = require(ReplicatedStorage.Data.Places)
local TeamSizes = require(ReplicatedStorage.Data.TeamSizes)
local Purchases = require(ReplicatedStorage.Data.Purchases)
local Maps = require(ReplicatedStorage.Data.Maps)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local RoundDescription = require(ReplicatedStorage.Classes.Data.RoundDescription)
local QueueGroup = require(ServerScriptService.Classes.Data.QueueGroup)
local PlayerData = require(ReplicatedStorage.Classes.Data.PlayerData)
local PlayerRoom = require(ServerScriptService.Classes.Map.PlayerRoom)

-- CONSTANTS
local MissionInfoStore = MemoryStoreService:GetHashMap("MissionInfo")
local MISSION_INFO_EXPIRE = 60*15

-- KNIT SERVICES
local QuotaService = require(ServerScriptService.Services.QuotaService)
local FloorService = require(ServerScriptService.Services.FloorService)
local MapSelectionService = require(ServerScriptService.Services.MapSelectionService)
local ElevatorService = require(ServerScriptService.Services.ElevatorService)
local NotificationService = require(ServerScriptService.Services.NotificationService)

-- SERVICE DEF
local MatchService = {
	Name = "MatchService",
	Client = {

	},
}

-- TYPEDEF
export type Service = typeof(MatchService)

function MatchService.KnitStart(self: Service)
	QueueGroup.GroupMatchFound:Connect(function(privateServerId: number, players: {Player}, roundDescription: RoundDescription.Class)
		self:LoadDataOntoServer(privateServerId, players, roundDescription)
	end)
end

function MatchService.SelectMatch(self: Service, players: {Player}, roundDescription: RoundDescription.Class): (boolean, string)
	local owner = players[1]
	
	if not owner then
		return false, "No players found."
	end
	
	local pData = PlayerData.GetPlayerData(owner)
	if not pData then
		return false, "Something went wrong retrieving data."
	end
	
	if #players > TeamSizes.Massive then
		return false, "Too many players in your group."
	elseif #players > TeamSizes.Large then
		local hasTicket = pData:IsTransportTicketAvailable(true)
		if not hasTicket then
			MarketplaceService:PromptProductPurchase(owner, Purchases.Products.MassiveTransportTicket.Id)
			return false, "You need a massive transport ticket to play with these many players."
		end
	elseif #players > TeamSizes.Normal then
		local hasTicket = pData:IsTransportTicketAvailable(false)
		if not hasTicket then
			MarketplaceService:PromptProductPurchase(owner, Purchases.Products.LargeTransportTicket.Id)
			return false, "You need a large transport ticket to play with these many players."
		end
	end
	
	for _, plr in players do
		if QueueGroup.GetPlayerGroup(plr) then
			return false, "A player in your group is in queue."
		end
	end
	
	local code, privateServerId = TeleportService:ReserveServer(Places.Round)
	
	local s, e = pcall(function()
		self:LoadDataOntoServer(privateServerId, players, roundDescription)
	end)
	
	if not s then
		warn("Error selecting match:\n"..e)
		return false, "An unexpected error occured, try again later."
	end
	
	ElevatorService:SetupGroup(players, function(remainingPlrs)
		for _, plr in remainingPlrs do
			ElevatorService:PlayDoorClose(plr)
			NotificationService:ShowTeleportGui(plr, roundDescription:GetMapData().Image, roundDescription.map, EnumUtil.GetItemName(Enums.Difficulty, roundDescription.difficulty))
		end
		local s, e = pcall(function()
			TeleportService:TeleportToPrivateServer(Places.Round, code, remainingPlrs)
		end)
		if not s then
			warn("Failed to teleport players to reserved server:\n"..e)
			for _, plr in remainingPlrs do
				plr:Kick("Teleport failed, please rejoin and try again.")
			end
		end
	end, false)
	
	return true, "Match selected, please board the elevator."
end

function MatchService.Client:SelectMatchCustom(player: Player, map: string, difficulty: Enums.Difficulty): (boolean, string)	
	assert(EnumUtil.IsValid(Enums.Difficulty, difficulty), "Parameter Difficulty of function SelectMatchCustom must be of Enums.Difficulty. Got "..tostring(difficulty))
	assert(Maps[map] ~= nil, "Invalid map for function SelectMatchCustom. Got "..map)

	local plrRoom = PlayerRoom.GetPlayerRoom(player)
	if not plrRoom then
		return false, "You must be a resident on the current floor to select a match."
	end

	local players = plrRoom:GetPlayersInRoom()

	for i = #players, 1, -1 do
		local guest = players[i]
		if not plrRoom:CanAccess(guest.UserId) then
			table.remove(players, i)
		end
	end

	local ind = table.find(players, player)

	if not ind then
		return false, "You must be in your room to select a match."
	end

	table.remove(players, ind)
	table.insert(players, 1, player)

	local mutator = MapSelectionService.MapMutators[map]
	local mutators = mutator and {mutator} or {}
	local roundDescription = RoundDescription.new(difficulty, map, mutators)

	local success, message = MatchService:SelectMatch(players, roundDescription)
	return success, message
end

function MatchService.Client:SelectMatch(player: Player, queueType: Enums.QueueType, queueIndex: number?): (boolean, string)
	assert(EnumUtil.IsValid(Enums.QueueType, queueType), "Parameter QueueType of function SelectMatch must be of Enums.QueueType. Got "..tostring(queueType))
	
	local pDat = PlayerData.GetPlayerData(player)
	if not pDat then
		return false, "Something went wrong retrieving data."
	end
	
	local plrRoom = PlayerRoom.GetPlayerRoom(player)
	if not plrRoom then
		return false, "You must be a resident on the current floor to select a match."
	end

	local players = plrRoom:GetPlayersInRoom()

	for i = #players, 1, -1 do
		local guest = players[i]
		if not plrRoom:CanAccess(guest.UserId) then
			table.remove(players, i)
		end
	end
	
	local ind = table.find(players, player)
	
	if not ind then
		return false, "You must be in your room to select a match."
	end
	
	table.remove(players, ind)
	table.insert(players, 1, player)

	local roundDescription
	if queueType == Enums.QueueType.Normal then
		assert(
			typeof(queueIndex) == "number"
				and queueIndex % 1 == 0
				and queueIndex >= 1
				and queueIndex <= #MapSelectionService.Queues
		)

		roundDescription = MapSelectionService.Queues[queueIndex]
	elseif queueType == Enums.QueueType.Daily then
		if not MapSelectionService.Daily then
			error(`Attempt to queue before daily has loaded!`)
		end
		roundDescription = MapSelectionService.Daily
	elseif queueType == Enums.QueueType.Weekly then
		if not MapSelectionService.Weekly then
			error(`Attempt to queue before weekly has loaded!`)
		end
		roundDescription = MapSelectionService.Weekly
	end
	
	if #players > TeamSizes.Massive then
		return false, "Too many players in your room."
	elseif #players > TeamSizes.Large then
		if not pDat:IsTransportTicketAvailable(true) then
			MarketplaceService:PromptProductPurchase(player, Purchases.Products.MassiveTransportTicket.Id)
			return false, "Please buy the Massive Transport Van Ticket and try again."
		end
	elseif #players > TeamSizes.Normal then
		if not pDat:IsTransportTicketAvailable(false) then
			MarketplaceService:PromptProductPurchase(player, Purchases.Products.LargeTransportTicket.Id)
			return false, "Please buy the Large Transport Van Ticket and try again."
		end
	end
	
	return MatchService:SelectMatch(players, roundDescription)
end

function MatchService.LoadDataOntoServer(self: Service, privateServerId: number, players: {Player}, roundDescription: RoundDescription.Class)
	local bestQuota = nil
	local bestQuotaFree = 0
	
	for _, plr in players do
		local quota = QuotaService:GetPlayerQuota(plr, Enums.PlayerQuota.MemoryMatchmaking)
		if not quota then
			continue
		end
		
		local free = quota:CalculateFree()
		if free > bestQuotaFree then
			bestQuotaFree = free
			bestQuota = quota
		end
	end
	
	if not bestQuota then
		bestQuota = QuotaService:GetServerQuota(Enums.ServerQuota.MemoryMatchmaking)
	end
	
	local reservation = bestQuota:Reserve(1)
	
	local s, e = pcall(function()
		MissionInfoStore:UpdateAsync(tostring(privateServerId), function(dat: any)			
			if typeof(dat) ~= "table" then
				dat = {
					
				}
			end
			
			if not dat.description then
				dat.description = roundDescription:Serialize()
			end
			
			if not dat.playerDat then
				dat.playerDat = {}
			end
			
			for _, plr in players do
				dat.playerDat[plr.UserId] = {
					ReturnFloor = FloorService.FloorId
				}
			end
			
			return dat
		end, MISSION_INFO_EXPIRE)
	end)
	
	bestQuota:FulfillReservation(reservation)
end

return MatchService