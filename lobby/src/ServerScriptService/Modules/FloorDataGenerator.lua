--!strict
-- SERVICES
local Players = game:GetService("Players")
local Group = game:GetService("GroupService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local TitleOverwrites = require(ReplicatedStorage.Data.TitleOverwrites)

local FloorDataGenerator = {}
FloorDataGenerator.NumRooms = 10
FloorDataGenerator.GroupId = 14942409
FloorDataGenerator.DefaultTitle = "Ghost Hunter"

-- TYPEDEF
export type PlayerData = {
	UserId: number,
	LastOnline: number,
	Title: string?,
	Guests: {number}?
}

export type Data = {
	Players: {
		PlayerData
	}
}
export type Raw = {
	Players: {
		[number | string]: PlayerData
	}
}

--[[
Parameters: RawFloorData (the unparsed floor data)
Returns: FloorData (the ready-to-use floor data)
]]
function FloorDataGenerator.Parse(rawDat: Raw): Data
	local ret = {Players = {}}
	
	for k, v in rawDat do
		if k == "Players" then
			continue
		end

		ret[k] = v
	end

	for rawInd, pl in rawDat.Players do
		local plrDat = table.clone(pl)
		
		local ind = tonumber(rawInd)
		if not ind then
			continue
		end
		
		ret.Players[ind] = plrDat
	end
	
	return ret
end

--[[
Parameters: FloorData (the floor data to modify), number (the user id of the player), string (the player's optional base title (will automatically overwrite based on group rank))
Returns: number (the index of the room the player was added to or nil if there were no open rooms)
]]
function FloorDataGenerator.AddPlayer(data: Data, userId: number, baseTitle: string?): number?
	local added = nil
	for roomInd = 1, FloorDataGenerator.NumRooms do
		if data.Players[roomInd] then
			continue
		end
		
		data.Players[roomInd] = {
			UserId = userId,
			LastOnline = os.time(),
			Title = baseTitle,
			Guests = {}
		}
		added = roomInd
		break
	end
	
	return added
end

--[[
Parameters: FloorData (the floor data to update), number (the index of the player to update the LastOnline of)
Sets the player's LastOnline to now.
]]
function FloorDataGenerator.UpdatePlayer(data: Data, index: number)
	if not data.Players[index] then
		return
	end
	
	data.Players[index].LastOnline = os.time()
end

--[[
Parameters: FloorData (the floor data to use), callback(PlayerData, number) (the player index/room number)) (the callback for each player)
]]
function FloorDataGenerator.ForEachPlayer(data: Data, callback)
	for index, playerData in data.Players do
		callback(playerData, index)
	end
end

--[[
Parameters: FloorData (the floor data to use), number (the user id of the player you want to get the index of),
Returns: number (the index of the player (aka the room number) in the floor data (nil if they are not on this floor))
]]
function FloorDataGenerator.FindPlayerIndex(data: Data, userId: number): number?
	for ind, playerDat in data.Players do
		if playerDat.UserId == userId then
			return ind
		end
	end
	
	return nil
end

--[[
Parameters: PlayerData (the player data to use)
Returns: number (the player's userId)
]]
function FloorDataGenerator.GetPlayerId(data: PlayerData): number
	return data.UserId
end

--[[
Parameters: FloorData (the floor data to remove the player from), number (the index of the player to remove (aka the room number))
Returns: boolean (whether or not there was a player at that index)
]]
function FloorDataGenerator.RemovePlayerAtIndex(data: Data, index: number): boolean
	local exists = data.Players[index] ~= nil
	data.Players[index] = nil
	
	return exists
end

--[[
Parameters: PlayerData (the player data to use)
Returns: {number} (an array of guest user ids or nil if there is no room with the index)
]]
function FloorDataGenerator.GetGuests(data: PlayerData): {number}
	return data.Guests or {}
end

--[[
Parameters: PlayerData (the player data to update), {number} (an array of the user ids of the guests)
]]
function FloorDataGenerator.SetGuests(data: PlayerData, guests: {number}?)
	data.Guests = if guests then table.clone(guests) else guests
end

--[[
Parameters: FloorData (the floor data to use), number (the index of the player (aka the room number)),
Returns: PlayerData (the data of the player if they exist {UserId = number, LastOnline = number})
]]
function FloorDataGenerator.GetPlayerAtIndex(data: Data, index: number): {UserId: number, LastOnline: number}
	return data.Players[index]
end

--[[
Parameters: PlayerData (the associated PlayerData)
Returns: string (the player's title (base title overwritten based on group rank etc))
]]
function FloorDataGenerator.GetTitleFromPlayerDataAsync(data: PlayerData): string
	local base = data.Title

	-- CREDIT: KieranI29 https://devforum.roblox.com/t/lock-me-there-is-a-way-to-get-a-users-rank-from-their-userid/1814481
	-- We use a pcall because GetGroupAsync is a Roblox web signal, and when the web is down, that function will not run properly in your script.
	local Success, Result = pcall(function()
		return Group:GetGroupsAsync(data.UserId)
	end)
	
	if not Success then
		warn("ERROR RETRIEVING PLAYER RANK:\n"..Result)
		return base or FloorDataGenerator.DefaultTitle
	end
	
	local rank = 0
	for _, value in Result do
		if value.Id == FloorDataGenerator.GroupId then
			rank = value.Rank
		end
	end
	
	for _, overwrite in TitleOverwrites do
		if rank >= overwrite.LowerRank and rank <= overwrite.UpperRank then
			if overwrite.Overwrite or not base then
				return overwrite.Title
			end
		end
	end
	
	return base or FloorDataGenerator.DefaultTitle
end

--[[
Returns: FloorData (an empty floor data with no players)
]]
function FloorDataGenerator.CreateNew(): Data
	return {
		Players = {
			
		}
	}
end

return FloorDataGenerator