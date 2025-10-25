--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

local HTTPService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local TeleportService = game:GetService("TeleportService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local Knit = require(ReplicatedStorage.Packages.Knit)
local Places = require(ReplicatedStorage.Data.Places)
local EnumUtil = require(ReplicatedStorage.Enums.Util)

-- CLASSES
local Quota = require(ServerScriptService.Classes.Util.Quota)
local RoundDescription = require(ReplicatedStorage.Classes.Data.RoundDescription)
local ParentClass = require(ReplicatedStorage.BaseClass)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONSTANTS
local QUEUE_ITEM_EXPIRATION = 60*60*2
local QUEUE_UPDATE_INTERVAL = 35
local QUEUE_BEFORE_READ_SIZE = 6
local QUEUE_AFTER_READ_SIZE = 5
local QUEUE_TOTAL_SIZE = QUEUE_BEFORE_READ_SIZE + QUEUE_AFTER_READ_SIZE + 1
local QUEUE_MATCHMAKE_REQUIREMENT = QUEUE_TOTAL_SIZE * 3
local MAX_INTERVAL_TIME = 60
local MIN_INTERVAL_TIME = 5
local BOARD_ELEVATOR_TIME = 20

-- KNIT SERVICES
local ElevatorService = require(ServerScriptService.Services.ElevatorService)
local NotificationService = require(ServerScriptService.Services.NotificationService)
local RegionService = require(ServerScriptService.Services.RegionService)

-- INITIALIZATION
local playerUpdateReservations: {[Player]: Quota.Reservation} = {}

local QueueGroup = {}
QueueGroup.__index = QueueGroup
QueueGroup.Groups = {} :: {Class}
QueueGroup.SERVER_ID = game.HttpService:GenerateGUID(false)
QueueGroup.PreparingPlayers = {}
QueueGroup.DescriptionCache = {} :: {[string]: RoundDescription.Class}
QueueGroup.PlayerMatchFound = EventEmitter.new() :: EventEmitter.Class<Player, number>
QueueGroup.GroupMatchFound = EventEmitter.new() :: EventEmitter.Class<number, {Player}, RoundDescription.Class>
QueueGroup.QUEUE_GROUP_SIZE = 4
setmetatable(QueueGroup, ParentClass)

-- TYPEDEF
export type Class = typeof(setmetatable({}::{
	_quotaService: Knit.Service,
	players: {Player},
	owner: Player,
	ownerQueueQuota: Quota.Class,
	queueType: Enums.QueueType,
	queueIdentifier: string,
	roundDescription: RoundDescription.Class,
	uuid: string,
	sortKey: number,
	startTime: number,
	_frameConn: RBXScriptConnection,
	_matchmakingIterationTimeWaited: number,
	_matchmakingTotalTimeWaited: number,
	_processingMatchmaking: boolean,
	mapId: string,
	destroying: boolean
}, QueueGroup)) & ParentClass.Class

export type QueueSuccessData = {
	Data: {any}
}
type QueueEntry = {
	State: number,
	ServerId: string,
	Players: {number}
}

function QueueGroup.new(players: {Player}, queueType: Enums.QueueType, queueIdentifier: string, roundDescription: RoundDescription.Class): Class
	local self = setmetatable({}, QueueGroup) :: Class
	self:_init(players, queueType, queueIdentifier, roundDescription) -- why is it complaining ?????
	return self
end

function QueueGroup._init(self: Class, players: {Player}, queueType: Enums.QueueType, queueIdentifier: string, roundDescription: RoundDescription.Class)
	ParentClass._init(self)
	self._quotaService = require(ServerScriptService.Services.QuotaService) :: Knit.Service
	
	QueueGroup.DescriptionCache[queueIdentifier] = roundDescription
	self.players = players
	self.owner = players[1]
	self.ownerQueueQuota = self._quotaService:GetPlayerQuota(self.owner, Enums.PlayerQuota.MemoryQueue)
	self.queueType = queueType
	self.queueIdentifier = queueIdentifier
	self.roundDescription = roundDescription
	self.sortKey = os.time()
	self.uuid = game.HttpService:GenerateGUID(false)
	self._matchmakingTotalTimeWaited = 0
	self._matchmakingIterationTimeWaited = 0
	self._processingMatchmaking = false
	self.mapId = QueueGroup.GetMapID(self.owner, self.queueIdentifier)
	self.startTime = game.Workspace:GetServerTimeNow()
	self.destroying = false

	-- mark the player as preparing and fail this queue if they were already preparing
	for _, player in self.players do
		if QueueGroup.PreparingPlayers[player] then
			error("Player(s) are already queueing")
		end

		QueueGroup.PreparingPlayers[player] = true
	end

	for _, player in self.players do
		QueueGroup.RemovePlayerFromGroups(player) -- make sure the player is not in any other queue groups

		-- get the player's queueing quota
		local queueQuota = self._quotaService:GetPlayerQuota(player, Enums.PlayerQuota.MemoryQueue)

		-- reserve the necessary quota or wait until available
		-- quota is reserved so the player can leave the queue whenever they want to without that quota being consumed first
		-- extra quota is reserved for the owner to be consumed when adding the group to the queue map
		playerUpdateReservations[player] = queueQuota:YieldUntilFree(self.owner == player and 2 or 1)
	end

	local success, errorm = pcall(function()
		self:_queue() -- lengthy task
	end)

	self.ownerQueueQuota:FulfillReservation(playerUpdateReservations[self.owner], 1)
	
	self._frameConn = RunService.Heartbeat:Connect(function(dt)
		if self.destroying then
			return
		end
		if not self._processingMatchmaking then
			self._matchmakingIterationTimeWaited += dt
		end
		self._matchmakingTotalTimeWaited += dt
		local mostFreeQuota = 0
		local freePlayer = nil
		for _, plr in self.players do
			local quota: Quota.Class? = self._quotaService:GetPlayerQuota(plr, Enums.PlayerQuota.MemoryMatchmaking)
			if not quota then
				continue
			end
			
			local free = quota:CalculateFree()
			if free > mostFreeQuota then
				mostFreeQuota = free
				freePlayer = plr
			end
		end
		
		if not freePlayer then
			return
		end
		
		local max = self._quotaService.Config.PlayerQuotas[Enums.PlayerQuota.MemoryMatchmaking]
		local timeReq
		if mostFreeQuota < QUEUE_MATCHMAKE_REQUIREMENT then
			timeReq = math.huge
		else
			local percent = (mostFreeQuota - QUEUE_MATCHMAKE_REQUIREMENT)/(max - QUEUE_MATCHMAKE_REQUIREMENT)
			timeReq = (MAX_INTERVAL_TIME - MIN_INTERVAL_TIME)*(1 - percent) + MIN_INTERVAL_TIME
		end
		if self._matchmakingIterationTimeWaited >= timeReq then
			self._matchmakingIterationTimeWaited = 0
			self:Matchmake(freePlayer)
		end
	end)

	-- mark the player as no longer preparing so they can requeue if they want to
	for _, player in self.players do
		QueueGroup.PreparingPlayers[player] = nil
	end

	if success then
		table.insert(QueueGroup.Groups, self)
	else
		error(errorm)
	end
	
	if self.owner.Parent ~= Players then
		self:Destroy()
	end
end

function QueueGroup._queue(self: Class)
	local map: MemoryStoreSortedMap = self:GetSortedMap()
	
	-- get the UserId list
	local ids = {}
	for i, player in self.players do
		ids[i] = player.UserId
	end
	
	-- add the players to the queue
	local success, err = pcall(function()
		map:SetAsync(self.uuid,{
			Players = ids,
			ServerId = QueueGroup.SERVER_ID,
			State = Enums.QueueGroupState.Searching
		}, QUEUE_ITEM_EXPIRATION, self.sortKey)
	end)
	
	-- incase roblox servers do a goofy
	if not success then
		-- remove the now unnecessary reservations
		for _, player in self.players do
			local queueQuota = self._quotaService:GetPlayerQuota(player, Enums.PlayerQuota.MemoryQueue)
			queueQuota:FulfillReservation(playerUpdateReservations[player])
			playerUpdateReservations[player] = nil
		end
		
		error(err)
	end
end

--[[
Parameters: player Player (the player to check if they are in this group)
Returns: if they are in this group
]]
function QueueGroup.ContainsPlayer(self: Class, player: Player): boolean
	return not not table.find(self.players, player)
end

function QueueGroup.GetMapID(playerForRegion: Player, identifier: string)
	return `{RegionService:GetPlayerRegionOrDefault(playerForRegion)}_queue/{identifier}`
end

function QueueGroup.GetSortedMap(self: Class): MemoryStoreSortedMap
	return MemoryStoreService:GetSortedMap(self.mapId)
end

function QueueGroup.Matchmake(self: Class, responsiblePlayer: Player)
	local quota = self._quotaService:GetPlayerQuota(responsiblePlayer, Enums.PlayerQuota.MemoryMatchmaking) :: Quota.Class
	if not quota then
		return
	end

	local reservation

	local s, e = pcall(function()
		reservation = quota:Reserve(QUEUE_MATCHMAKE_REQUIREMENT)
	end)

	if not s or not reservation then
		warn("Failed to reserve quota for matchmaking for "..responsiblePlayer.Name.."'s queue group.")
		return
	end
	
	self._processingMatchmaking = true

	local map = self:GetSortedMap()
	local beforeRev

	local s, e = pcall(function()
		beforeRev = map:GetRangeAsync(Enum.SortDirection.Descending, QUEUE_BEFORE_READ_SIZE, nil, {key = self.uuid, sortKey = self.sortKey})
	end)
	
	if not s then
		quota:FulfillReservation(reservation, QUEUE_BEFORE_READ_SIZE)
		warn("Failed to read before range during matchmaking:\n"..e)
		quota:ForgiveReservation(reservation)
		self._processingMatchmaking = false
		return
	end
	
	local before = {}
	for i = #beforeRev, 1, -1 do
		table.insert(before, beforeRev[i])
	end
	
	local beforeConsume = math.max(1, #before)
	quota:FulfillReservation(reservation, beforeConsume)
	
	local afterReadAmt = QUEUE_AFTER_READ_SIZE + 1 + (QUEUE_BEFORE_READ_SIZE - beforeConsume)
	
	local after
	s, e = pcall(function()
		after = map:GetRangeAsync(Enum.SortDirection.Ascending, afterReadAmt, #before > 0 and {key = before[#before].key, sortKey = before[#before].sortKey} or nil)
	end)
	
	if not s then
		quota:FulfillReservation(reservation, afterReadAmt)
		warn("Failed to read after range during matchmaking:\n"..e)
		quota:ForgiveReservation(reservation)
		self._processingMatchmaking = false
		return
	end

	quota:FulfillReservation(reservation, math.max(1, #after))
	
	local result = table.clone(before)
	for i = 1, #after do
		table.insert(result, after[i])
	end

	local available = {}
	local remove = {}

	for _, item in result do
		local isAvailable = true
		local val, sk
		local s, e = pcall(function()
			val, sk = map:UpdateAsync(item.key, function(dat, sortKey): (any?, any?)
				if not dat then
					isAvailable = false
					return nil
				end

				if typeof(dat) ~= "table" or not dat.State or not dat.ServerId or typeof(dat.Players) ~= "table" or #dat.Players == 0 then
					table.insert(remove, item.key)
					isAvailable = false
					return nil
				end

				if dat.State == Enums.QueueGroupState.Searching then
					dat.State = Enums.QueueGroupState.Handling
					return dat, sortKey
				end
				
				isAvailable = false
				return nil
			end, QUEUE_ITEM_EXPIRATION)
		end)
		
		if not s then
			warn("Failed to update sorted map data for matchmaking:\n"..e)
			isAvailable = false
		end
		if isAvailable then
			table.insert(available, {uuid = item.key, value = val :: QueueEntry, sortKey = sk})
		end
		quota:FulfillReservation(reservation, 1)
	end
	
	local groups = {} :: {{
		Players: {number},
		ServerIds: {string},
		Uuids: {string}
	}}
	for _, party in available do
		local numPlrs = #party.value.Players
		local groupFound = false
		for _, group in groups do
			if #group.Players <= QueueGroup.QUEUE_GROUP_SIZE - numPlrs then
				table.insert(group.Uuids, party.uuid)
				if not table.find(group.ServerIds, party.value.ServerId) then
					table.insert(group.ServerIds, party.value.ServerId)
				end
				for _, plr in party.value.Players do
					table.insert(group.Players, plr)
				end
				groupFound = true
				break
			end
		end
		
		if not groupFound then
			table.insert(groups, {
				Players = party.value.Players,
				ServerIds = {party.value.ServerId},
				Uuids = {party.uuid}
			})
		end
	end
	
	for _, group in groups do
		if #group.Players < QueueGroup.QUEUE_GROUP_SIZE then
			continue
		end
		
		local code, privateServerId = TeleportService:ReserveServer(Places.Round)
		
		for _, serverId in group.ServerIds do
			local s, e = pcall(function()
				MessagingService:PublishAsync(serverId.."_queue", {Enums.QueueMessageType.ServerFound, code, privateServerId, group.Players, self.queueIdentifier} :: {any})
			end)
			if not s then
				warn("Failed to notify server of successful matchmaking:\n"..e)
			end
		end
		
		for _, uuid in group.Uuids do
			table.insert(remove, uuid)
		end
	end
	
	for _, party in available do
		if table.find(remove, party.uuid) then
			continue
		end
		
		local s, e = pcall(function()
			map:UpdateAsync(party.uuid, function(dat, sortKey): (any?, any?)
				if not dat then
					return nil
				end

				if typeof(dat) ~= "table" or not dat.State then
					return nil
				end

				if dat.State == Enums.QueueGroupState.Handling then
					dat.State = Enums.QueueGroupState.Searching
					return dat, sortKey
				end

				return nil
			end, QUEUE_ITEM_EXPIRATION)
		end)
		
		if not s then
			warn("Failed to update group status to searching for group "..party.uuid.." after failed matchmaking! Error:\n"..e)
		end
		
		quota:FulfillReservation(reservation, 1)
	end
	
	for _, uuid in remove do
		local s, e = pcall(function()
			map:RemoveAsync(uuid)
		end)
		
		if not s then
			warn(`Failed to remove entry {uuid} from map:\n{e}`)
		end
		
		quota:FulfillReservation(reservation, 1)
	end
	
	quota:ForgiveReservation(reservation)
	self._processingMatchmaking = false
	
	local found = false
	for _, entry in after do
		if entry.key == self.uuid then
			found = true
			break
		end
	end
	
	if not found then
		task.spawn(function()
			self:Destroy()
		end)
	end
end

--[[
Parameters: player Player (the player to remove from the group)
Returns: if they were in the group
]]
function QueueGroup.RemovePlayer(self: Class, player: Player): boolean
	-- remove the player from the player list
	local i = table.find(self.players, player)
	if not i then
		return false
	end
	table.remove(self.players, i)
	
	if player == self.owner then
		-- do not queue without the owner, so destroy this group. This will handle the appropriate reserved quota
		self:Destroy()
	else
		-- free up the dictionary for new reservations
		local r = playerUpdateReservations[player]
		playerUpdateReservations[player] = nil
		local queueQuota = self._quotaService:GetPlayerQuota(player, Enums.PlayerQuota.MemoryQueue)
		
		-- remove the user from the queue data
		local map: MemoryStoreSortedMap = self:GetSortedMap()
		local success, err = pcall(function()
			map:UpdateAsync(self.uuid, function(current, key)
				-- make sure data is correct to remove the player from it
				if not current or not current[1] then
					warn("Problem while removing player from queue: appropriate queue data does not exist in the sorted map.")
					return current, key
				end
				
				-- remove the player from the data
				local i = table.find(current[1], player.UserId)
				if i then
					table.remove(current[1], i)
				else
					warn("Problem while removing player from queue: attempted to remove player from queue, but they were not in it according to the sorted map.")
				end
				
				return current, key
			end, QUEUE_ITEM_EXPIRATION)
		end)
		
		-- fulfil the player's quota reservation
		queueQuota:FulfullReservation(r)
		
		if not success then
			error(err)
		end
	end
	
	return true
end

--[[
Unqueues group
Returns: if it was queued
]]
function QueueGroup.Destroy(self: Class): boolean
	self.destroying = true
	self._frameConn:Disconnect()
	
	-- remove from the groups table
	local i = table.find(QueueGroup.Groups, self)
	if not i then
		return false
	end
	table.remove(QueueGroup.Groups, i)
	
	-- forgive the player's leaving reservations
	for _, player in self.players do
		local queueQuota = self._quotaService:GetPlayerQuota(player, Enums.PlayerQuota.MemoryQueue)
		queueQuota:ForgiveReservation(playerUpdateReservations[player])
		playerUpdateReservations[player] = nil
	end
	
	-- re-reserve the quota for the owner
	local r = self.ownerQueueQuota:Reserve(1)
	
	-- remove the group from the queue
	local map: MemoryStoreSortedMap = self:GetSortedMap()
	local success, err = pcall(function()
		map:RemoveAsync(self.uuid)
	end)
	
	-- fulfil the quota
	self.ownerQueueQuota:FulfillReservation(r)
	
	-- incase roblox servers goof
	if not success then
		warn("ERROR DESTROYING GROUP: "..err)
	end
	
	return true
end

--[[
Parameters: player Player (the player to remove from their group)
Returns: if they were in a group
]]
function QueueGroup.RemovePlayerFromGroups(player: Player): boolean
	for _, group in QueueGroup.Groups do
		local removed = group:RemovePlayer(player)
		if removed then
			return true
		end
	end
	return false
end

--[[
Parameters: player Player (the player to find the group of)
Returns: group QueueGroup (the player's group (if they are in one))
]]
function QueueGroup.GetPlayerGroup(player: Player): Class?
	for _, group in QueueGroup.Groups do
		if group:ContainsPlayer(player) then
			return group
		end
	end
	return nil
end

--[[
Parameters: callback? -> boolean (the callback that returns whether or not a group should be destroyed, nil if destroy all)
]]
function QueueGroup.DeleteAll(filter: ((Class) -> (boolean))?)
	for _, group in QueueGroup.Groups do
		if filter and not filter(group) then
			continue
		end
		task.spawn(function()
			group:Destroy()
		end)
	end
end

-- get ready to handle queue success
task.spawn(function()
	MessagingService:SubscribeAsync(
		QueueGroup.SERVER_ID.."_queue",
		function(data: QueueSuccessData, sentTimestamp: number)
			local message = data.Data
			if not message then
				return
			end

			if message[1] == Enums.QueueMessageType.ServerFound then
				local code = message[2]
				local privateServerId = message[3]
				local ids = message[4]
				local identifier = message[5]
				
				local players = {}
				for _, id in ids do
					local player = game.Players:GetPlayerByUserId(id)
					if player then
						table.insert(players, player)
						QueueGroup.PlayerMatchFound:Fire(player, sentTimestamp + BOARD_ELEVATOR_TIME - os.time() + game.Workspace:GetServerTimeNow())
					end
				end

				if #players == 0 then
					return
				end
				
				local elevatorGroups = {}
				local groups = {}
				for _, group in QueueGroup.Groups do
					if table.find(players, group.owner) then
						table.insert(groups, group)
						task.spawn(function()
							group:Destroy()
						end)
					end
				end				
				
				local description = QueueGroup.DescriptionCache[identifier]
				if not description then
					return
				end
				
				for _, group in groups do
					table.insert(elevatorGroups, ElevatorService:SetupGroup(group.players, function(plrs)
						for _, plr in plrs do
							ElevatorService:PlayDoorClose(plr)
							NotificationService:ShowTeleportGui(plr, description:GetMapData().Image, description.map, EnumUtil.GetItemName(Enums.Difficulty, description.difficulty))
						end
					end, false))
				end
				
				QueueGroup.GroupMatchFound:Fire(privateServerId, players, description)

				print("Queue server found for "..players[1].Name.."'s group! Code: "..code)		
				task.delay(sentTimestamp + BOARD_ELEVATOR_TIME - os.time(), function()
					local remainingPlrs = {}
					for _, plr in players do
						if plr.Parent == Players then
							table.insert(remainingPlrs, plr)
						end
					end
					for _, plr in remainingPlrs do							
						ElevatorService:PlayDoorClose(plr)
						NotificationService:ShowTeleportGui(plr, description:GetMapData().Image, description.map, EnumUtil.GetItemName(Enums.Difficulty, description.difficulty))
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
				end)
			end
		end
	)

	print("subscribed")
end)

-- handle player leaving
Players.PlayerRemoving:Connect(function(player: Player)
	QueueGroup.RemovePlayerFromGroups(player)
end)

return QueueGroup