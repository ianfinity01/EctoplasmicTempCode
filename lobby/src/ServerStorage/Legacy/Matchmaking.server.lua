-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TeleportService = game:GetService("TeleportService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")
local HTTPService = game:GetService("HttpService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)

-- CONSTANTS
local MATCH_PLACE_ID = 15960481362 -- CHANGE
local QUEUE_ITEM_EXPIRATION = 1200
local QUEUE_UPDATE_INTERVAL = 30
local QUEUE_READ_SIZE = 15
local DEFAULT_SERVER_LOCATION = "NA"
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ServerRegion = nil
do -- getting server region
	local success, locationInfo = pcall(function()
		return HTTPService:JSONDecode(HTTPService:GetAsync("http://ip-api.com/json/"))
	end)
	
	if success then
		ServerRegion = locationInfo.continentCode or DEFAULT_SERVER_LOCATION
	else
		warn("FAILED TO RETRIEVE SERVER LOCATION")
		ServerRegion = DEFAULT_SERVER_LOCATION
	end
end
local QueueDataStore = DataStoreService:GetDataStore("MMQStore") -- used for storing the status of queue items

-- INITIALIZATION
local serverQueuedPlayers = {} -- Key: Player. Value: {Type = Enums.QueueType, UUID = Queue Item UUID}
-- FUNCTIONS
--[[
Parameters: queueType Enums.QueueType (the queue type to retrieve)
QUEUE IS BASED ON SERVER LOCATION
Returns: MemoryStoreQueue
]]
local function getMemoryStoreForQueue(queueType): MemoryStoreQueue
	return MemoryStoreService:GetQueue(ServerRegion.."_MMQ_"..tostring(queueType))
end

--[[
Parameters: Player (player to remove from their MMQ)
Returns: success (whether or not they were removed from queue)
]]
local function removeFromQueue(player: Player): boolean
	local queueData = serverQueuedPlayers[player]
	
	if not queueData then
		return true
	end
	
	local uuid = queueData.UUID
	local success, errorM = pcall(function()
		QueueDataStore:RemoveAsync(uuid)
	end)
	
	if not success then
		warn("ERROR WHILE REMOVING PLAYER FROM QUEUE: "..errorM)
	else
		serverQueuedPlayers[player] = nil
	end
	
	return success
end

--[[
Parameters: Player (player to get the queue data of)
Returns: {Id number (player's User id), Level number (the integer level of the player), UUID string A unique queue data uuid}
]]
local function getPlayerQueueData(player: Player)
	return {
		player.UserId,
		1,
		HTTPService:GenerateGUID(false)
	}
end

--[[
Parameters: Player (player to add to MMQ), queueType (type of queue to add them to)
Returns: success (whether or not they were added to the queue)
]]
local function addToQueue(player: Player, queueType): boolean
	assert(EnumUtil.IsValid(Enums.QueueType, queueType), "Parameter QueueType of function addToQueue must be of Enums.QueueType. Got "..tostring(queueType))
	
	if not removeFromQueue(player) then
		return
	end
	
	local queueData = getPlayerQueueData(player)
	local uuid = queueData[3]
	
	local success, errorM = pcall(function()
		QueueDataStore:SetAsync(uuid, {0}) -- Status: 0 = queueing, 1 = queue attempting, 2 = found server (data does not exist if they are not queueing)
	end)
	
	if not success then
		warn("ERROR WHILE UPDAING QUEUE STATUS: " .. errorM)
	end

	local queue = getMemoryStoreForQueue(queueType)
	local success, errorM = pcall(function()
		queue:AddAsync(queueData, QUEUE_ITEM_EXPIRATION) -- add player's data to the queue, expire after 20 minutes
	end)

	if not success then
		warn("ERROR WHILE ADDING PLAYER TO QUEUE: "..errorM)
		local success2 = pcall(function()
			QueueDataStore:RemoveAsync(uuid)
		end)
		if not success2 then
			warn("ERROR WHILE REMOVING PLAYER FROM QUEUE STATUS DATASTORE AFTER FAILING TO ADD TO QUEUE (memory leak): "..errorM)
		end
	else
		serverQueuedPlayers[player] = {
			Type = queueType,
			UUID = uuid
		}
	end

	return success
end

-- REMOTES
Remotes:WaitForChild("Queue").OnServerEvent:Connect(addToQueue)
Remotes:WaitForChild("Unqueue").OnServerEvent:Connect(removeFromQueue)

-- EVENTS
game.Players.PlayerRemoving:Connect(removeFromQueue)

-- MESSAGES
local conns = {}
game.Players.PlayerAdded:Connect(function(player)
	conns[player] = MessagingService:SubscribeAsync(tostring(player.UserId).."_QUEUE", function(dat)
		local message = dat.Data
		if not message then
			return
		end
		
		if message[1] == Enums.QueueMessageType.ServerFound then
			local code = message[2]
			print("Queue server found for player "..player.Name.."! Code: "..code)
			TeleportService:TeleportToPrivateServer(MATCH_PLACE_ID, code, {player})
		end
	end)
end)

game.Players.PlayerRemoving:Connect(function(player)
	if conns[player] then
		conns[player]:Disconnect()
		conns[player] = nil
	end
end)

-- MANAGEMENT LOOP
while wait(QUEUE_UPDATE_INTERVAL) do
	local queueTypes = {} -- all the queues that a player in this server is currently in
	
	for player, dat in pairs(serverQueuedPlayers) do -- for every queued player
		local queueType = dat.Type -- get the type they are queued for
		if not table.find(queueTypes, queueType) then -- add it to the list if it isnt already there
			table.insert(queueTypes, queueType)
		end
	end
	
	for _, queueType in pairs(queueTypes) do -- for every queue a player in this server is currently in
		local queue = getMemoryStoreForQueue(queueType) -- get the memory store
		local dats, removeId = queue:ReadAsync(QUEUE_READ_SIZE)
		local groupSize = tonumber(queueType) -- using tonumber as a formality, because of how I set up enums, it is already a number.
		
		local validDats = {} -- the datas of players that are actually still queued
		for _, dat in pairs(dats) do
			local uuid = dat[3] -- get the uuid of the data
			local success = false
			pcall(function()
				QueueDataStore:UpdateAsync(uuid, function(dat) -- check if they are still queued, and if so, update their status to queue attempt
					if not dat then
						return dat
					end
					
					if dat[1] == 0 then
						dat[1] = 1
						success = true
						return dat
					end
				end)
			end)
			if success then -- they are still queued so add them to the list
				table.insert(validDats, dat)
			end
		end
		
		validDats = table.sort(validDats, function(a, b) -- sort based on level so that people are more likely to be put with similar levels
			return a[2] > b[2] -- compare levels
		end)
		
		local remaining = #validDats % groupSize -- people who will not fit into the group
		local removedDats = {} -- players who were queued but didnt fit into the group
		
		for i = 1, remaining do -- remove players who will not fit into a group
			if math.random(1, 2) == 2 then -- randomly remove from either the start or end of the list
				table.insert(removedDats, validDats[#validDats])
				table.remove(validDats, #validDats)
			else
				table.insert(removedDats, validDats[1])
				table.remove(validDats, 1)
			end
		end
		
		local numGroups = #validDats/groupSize
		local groups = {} -- the groups the players will be split into
		
		local i = 1
		for groupInd = 1, numGroups do -- split the players into the groups
			groups[groupInd] = {}
			for playerInd = 1, groupSize do
				local dat = validDats[i]
				table.insert(groups[groupInd], dat)
				i += 1
			end
		end
		
		queue:RemoveAsync(removeId) -- clear this data from the memory store
		for _, removedDat in pairs(removedDats) do -- add back the valid players that did not get into a group
			queue:AddAsync(removedDat, QUEUE_ITEM_EXPIRATION, 2) -- find these players first (higher priority)
		end
		
		local messages = {} -- the messages that need to be sent out
		
		for _, group in pairs(groups) do -- for every group
			local code, id = nil, nil
			local success, errorM = pcall(function() -- reserve a server for them
				code, id = TeleportService:ReserveServer(MATCH_PLACE_ID) 
			end)
			if not success then
				warn("FAILED TO RESERVE SERVER FOR GROUP IN MATCHMAKING: "..errorM)
				continue
			end
			for _, dat in pairs(group) do -- remove players from queue
				local uuid = dat[3]
				local userId = dat[1]
				local success, errorM = pcall(function() -- update their queue data
					QueueDataStore:UpdateAsync(uuid, function(_)
						dat[1] = 2
						dat[2] = code
						return dat
					end)
				end)
				if not success then
					warn("ERROR IN MATCHMAKING (FAILED TO UPDATE PLAYER'S QUEUE DATA AFTER SUCCESSFULLY FINDING MATCH): "..errorM)
				end
				messages[userId] = code
			end
		end
		
		-- send out messages
		for recieverId, code in pairs(messages) do
			MessagingService:PublishAsync(tostring(recieverId).."_QUEUE", {Enums.QueueMessageType.ServerFound, code})
		end
	end
end