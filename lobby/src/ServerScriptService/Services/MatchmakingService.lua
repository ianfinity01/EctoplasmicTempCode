--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TeleportService = game:GetService("TeleportService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")
local HTTPService = game:GetService("HttpService")
local Players = game:GetService("Players")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Quota = require(ServerScriptService.Classes.Util.Quota)
local QueueGroup = require(ServerScriptService.Classes.Data.QueueGroup)
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local PlayerRoom = require(ServerScriptService.Classes.Map.PlayerRoom)

-- KNIT SERVICES
local QuotaService = require(ServerScriptService.Services.QuotaService)
local MatchService = require(ServerScriptService.Services.MatchService)
local MapSelectionService = require(ServerScriptService.Services.MapSelectionService)
local ElevatorService = require(ServerScriptService.Services.ElevatorService)

-- SERVICE DEF
local MatchmakingService = {
	Name = "MatchmakingService",
	Client = {
		GroupData = Knit.CreateProperty(false)
	},
	Config = {
		UpdateUIDelay = 0.2,
		InRoomUpdateDelay = 0.2
	}
}

-- TYPEDEF
export type Service = typeof(MatchmakingService)

--[[
Parameters: Player (player to remove from their group)
Returns: success (whether or not they were removed from queue)
]]
function MatchmakingService.RemoveFromQueue(self: Service, player: Player): boolean
	local removed = false
	local success, err = pcall(function()
		removed = QueueGroup.RemovePlayerFromGroups(player)
	end)
	if not success then
		removed = false
		warn("ERROR REMOVING PLAYER FROM GROUP: "..err)
	end
	return removed 
end

--[[
Parameters: Players (player to queue), Enums.QueueType (type of queue to add them to), integer? (the index of the queue (only necessary of the queueType is Enums.QueueType.Normal))
Returns: success (whether or not they were added to the queue)
]]
function MatchmakingService.QueuePlayers(self: Service, players: {Player}, queueType: Enums.QueueType, queueIndex: number?): (boolean, string)
	assert(EnumUtil.IsValid(Enums.QueueType, queueType), "Parameter QueueType of function addToQueue must be of Enums.QueueType. Got "..tostring(queueType))
	
	if #players >= QueueGroup.QUEUE_GROUP_SIZE then
		return MatchService.Client:SelectMatch(players[1], queueType, queueIndex)
	end
	
	local queueIdentifier = tostring(queueType)
	local roundDescription
	
	if queueType == Enums.QueueType.Normal then
		assert(
			typeof(queueIndex) == "number"
				and queueIndex % 1 == 0
				and queueIndex >= 1
				and queueIndex <= #MapSelectionService.Queues
		)
		
		queueIdentifier ..= `{tostring(queueIndex)}_{MapSelectionService.MainSeed}`
		roundDescription = MapSelectionService.Queues[queueIndex]
	elseif queueType == Enums.QueueType.Daily then
		queueIdentifier ..= `{MapSelectionService.DailySeed}`
		if not MapSelectionService.Daily then
			error(`Attempt to queue before daily has loaded!`)
		end
		roundDescription = MapSelectionService.Daily
	elseif queueType == Enums.QueueType.Weekly then
		queueIdentifier ..= `{MapSelectionService.WeeklySeed}`
		if not MapSelectionService.Weekly then
			error(`Attempt to queue before weekly has loaded!`)
		end
		roundDescription = MapSelectionService.Weekly
	end

	local success, err = pcall(function()
		local group = QueueGroup.new(players, queueType, queueIdentifier, roundDescription)
	end)

	if not success then
		warn("ERROR QUEUEING PLAYERS: "..err)
		return false, "Something unexpected went wrong"
	end
	
	for _, player in players do
		ElevatorService:ClearStatus(player)
	end

	return true, "You have entered the queue."
end

--[[
Parameters: Enums.QueueType? (the queueType to unqueue (nil if unqueue all types))
]]
function MatchmakingService.UnqueueAll(self: Service, queueType: Enums.QueueType?)
	if queueType then
		QueueGroup.DeleteAll(function(group)
			return group.queueType == queueType
		end)
	else
		QueueGroup.DeleteAll()
	end
end

function MatchmakingService.Client:Queue(player: Player, queueType: Enums.QueueType, queueIndex: number?): (boolean, string)
	local plrRoom = PlayerRoom.GetPlayerRoom(player)
	if not plrRoom then
		return false, "You must be a resident on the current floor to queue"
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
		return false, "You must be in your room to start a queue"
	end
	
	table.remove(players, ind)
	table.insert(players, 1, player)
	
	return MatchmakingService:QueuePlayers(players, queueType, queueIndex)
end

function MatchmakingService.Client:Unqueue(player)
	return MatchmakingService:RemoveFromQueue(player)
end

function MatchmakingService.KnitStart(self: Service)
	task.spawn(function()
		while task.wait(self.Config.UpdateUIDelay) do
			for _, player in Players:GetPlayers() do
				local existingData = self.Client.GroupData:GetFor(player)
				if existingData and existingData.Status == Enums.MatchmakingStatus.Complete and existingData.SendTime >= game.Workspace:GetServerTimeNow() then
					continue
				end
				
				local group = QueueGroup.GetPlayerGroup(player)
				
				if QueueGroup.PreparingPlayers[player] then
					self.Client.GroupData:SetFor(player, {
						PartySize = nil,
						Difficulty = nil,
						Map = nil,
						StartTime = nil,
						Status = Enums.MatchmakingStatus.Queueing
					})
					continue
				end
				
				if not group then
					if self.Client.GroupData:GetFor(player) then
						self.Client.GroupData:SetFor(player, nil)
					end
					continue
				end
				
				self.Client.GroupData:SetFor(player, {
					PartySize = #group.players,
					Difficulty = group.roundDescription.difficulty,
					Map = group.roundDescription.map,
					StartTime = group.startTime,
					Status = Enums.MatchmakingStatus.Searching
				})
			end
		end
	end)
	
	task.spawn(function()
		while task.wait(self.Config.InRoomUpdateDelay) do
			for _, player in Players:GetPlayers() do
				local group = QueueGroup.GetPlayerGroup(player)

				if not group then
					continue
				end
				
				local plrRoom = PlayerRoom.GetPlayerIdRoom(group.owner.UserId)
				if not plrRoom then -- ?? you need to have a room to start a queue?
					continue
				end
				
				if not plrRoom:IsPlayerInRoom(player) then
					task.spawn(function()
						group:RemovePlayer(player)
					end)
				end
			end
		end
	end)
	
	QueueGroup.PlayerMatchFound:Connect(function(plr, teleportTime)
		self.Client.GroupData:SetFor(plr, {
			Status = Enums.MatchmakingStatus.Complete,
			SendTime = teleportTime
		})
	end)
end

return MatchmakingService