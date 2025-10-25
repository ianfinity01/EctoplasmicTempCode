--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ClientPlayerRoom = require(ReplicatedStorage.Classes.Map.PlayerRoom)

local PlayerRoom = {}
PlayerRoom.MAX_GUESTS = ClientPlayerRoom.MAX_GUESTS
PlayerRoom.__index = PlayerRoom

local Room = require(ReplicatedStorage.Classes.Map.Room)
setmetatable(PlayerRoom, Room)

PlayerRoom.PlayerRooms = {}
PlayerRoom.RoomPlayerChanged = EventEmitter.new()
PlayerRoom.RoomGuestAdded = EventEmitter.new()
PlayerRoom.RoomGuestRemoved = EventEmitter.new()

-- TYPEDEF
export type Class = typeof(setmetatable({}::{
	playerId: number?,
	player: Player?,
	playerChanged: EventEmitter.Class<Player?>,
	guests: {number},
	guestAdded: EventEmitter.Class<number>,
	guestRemoved: EventEmitter.Class<number>,
	_plrChangeConn: EventEmitter.Connection,
	model: ClientPlayerRoom.RoomModel
}, PlayerRoom)) & Room.Class


function PlayerRoom.new(playerId: number?, boundingBox: Part, model: ClientPlayerRoom.RoomModel, floor: number, guests: {number}?): Class
	local self = setmetatable({}, PlayerRoom) :: Class
	self:_init(playerId, boundingBox, model, floor, guests)

	return self
end

function PlayerRoom._init(self: Class, playerId: number?, boundingBox: Part, model: ClientPlayerRoom.RoomModel, floor: number, guests: {number}?)
	Room._init(self, boundingBox, model, floor)
	
	self.playerId = playerId
	self.player = playerId and Players:GetPlayerByUserId(playerId)
	self.playerChanged = EventEmitter.new()
	self.guests = guests or {}
	self.guestAdded = EventEmitter.new()
	self.guestRemoved = EventEmitter.new()
	
	local numberString = model.Name
	if string.len(numberString) == 1 then
		numberString = "0"..numberString
	end
	
	model.Plaque.Main.Surface.RoomNumber.Text = numberString
	
	task.spawn(function()
		self:_loadNameAsync()
	end)
	self._plrChangeConn = self.playerChanged:Connect(function()
		self:_loadNameAsync()
	end)
	
	table.insert(PlayerRoom.PlayerRooms, self)
end

--[[
Parameters: number (the userId to make a guest of this room)
Returns: boolean (whether or not it added the guest (it wont if they're already a guest or if there are too many guests))
]]
function PlayerRoom.AddGuest(self: Class, userId: number): boolean
	if #self.guests >= PlayerRoom.MAX_GUESTS then
		return false
	end
	
	if table.find(self.guests, userId) then
		return false
	end
	
	table.insert(self.guests, userId)
	self.guestAdded:Fire(userId)
	PlayerRoom.RoomGuestAdded:Fire(self, userId)
	return true
end

--[[
Parameters: number (the userId to remove as a guest of this room)
Returns: boolean (whether or not they were a guest)
]]
function PlayerRoom.RemoveGuest(self: Class, userId: number): boolean
	local ind = table.find(self.guests, userId)
	
	if not ind then
		return false
	end
	
	table.remove(self.guests, ind)
	self.guestRemoved:Fire(userId)
	PlayerRoom.RoomGuestRemoved:Fire(self, userId)
	return true
end

--[[
Parameters: {number} (the array of guest user ids), boolean (whether or not to **not** fire guestRemoved and guestAdded events)
]]
function PlayerRoom.SetGuests(self: Class, guests: {number}, supressEvent: boolean?)
	local oldGuests = self.guests
	local newGuests = table.clone(guests)
	
	self.guests = newGuests
	
	if supressEvent then
		return
	end
	
	for _, oldGuest in oldGuests :: {number} do
		if not table.find(newGuests, oldGuest) then
			self.guestRemoved:Fire(oldGuest)
			PlayerRoom.RoomGuestRemoved:Fire(self, oldGuest)
		end
	end
	
	for _, newGuest in newGuests do
		if not table.find(oldGuests, newGuest) then
			self.guestAdded:Fire(newGuest)
			PlayerRoom.RoomGuestAdded:Fire(self, newGuest)
		end
	end
end

function PlayerRoom._loadNameAsync(self: Class)
	local label = self.model.Plaque.Main.Surface.Username
	
	if not self.playerId then -- NO PLAYER ASSIGNED
		label.Text = "UNOCCUPIED"
		return
	end
	
	label.Text = "--"
	
	local name
	local success, errorm = pcall(function()
		name = Players:GetNameFromUserIdAsync(self.playerId)
	end)
	
	if not success then
		warn("ERROR RETRIEVING RESIDENT USERNAME:\n"..errorm)
	else
		label.Text = name
	end
end

function PlayerRoom.SetPlayerTitle(self: Class, title: string)
	self.model.Plaque.Main.Surface.Title.Text = title
end

--[[
Parameters: number (the userId to set as the owner of this room, fires playerChanged event)
]]
function PlayerRoom.SetPlayerId(self: Class, playerId: number)
	if self.playerId == playerId then
		return
	end
	
	self.playerId = playerId
	self.player = playerId and Players:GetPlayerByUserId(playerId)
	
	self.playerChanged:Emit(self.player)
	PlayerRoom.RoomPlayerChanged:Emit(self, self.player)
end

--[[
Parameters: Enums.PlantState (the plant state to have the room display)
]]
function PlayerRoom.SetPlantState(self: Class, state: Enums.PlantState)
	-- destroy existing plants
	if self.model.Pot1:FindFirstChild("Plant") then
		self.model.Pot1.Plant:Destroy()
	end
	if self.model.Pot2:FindFirstChild("Plant") then
		self.model.Pot2.Plant:Destroy()
	end
	
	local model1, model2
	if state == Enums.PlantState.Healthy then
		model1 = ServerStorage.PlantStates.New1
		model2 = ServerStorage.PlantStates.New2
	elseif state == Enums.PlantState.Old then
		model1 = ServerStorage.PlantStates.Old1
		model2 = ServerStorage.PlantStates.Old2
	elseif state == Enums.PlantState.Dead then
		model1 = ServerStorage.PlantStates.Dead1
		model2 = ServerStorage.PlantStates.Dead2
	end
	
	if not model1 then -- no plant
		return
	end
	
	-- make new plants
	model1 = model1:Clone()
	model2 = model2:Clone()
	
	model1.Name, model2.Name = "Plant", "Plant"
	model1.Parent, model2.Parent = self.model.Pot1, self.model.Pot2
	model1.Pot.Part1, model2.Pot.Part1 = model1.Parent.Pot, model2.Parent.Pot
end

--[[
Parameters: Player (the player to set as the owner of this room, fires playerChanged event)
]]
function PlayerRoom._setPlayer(self: Class, player: Player?)
	if self.player == player then
		return
	end
	
	self.player = player
	self.playerChanged:Emit(player)
	PlayerRoom.RoomPlayerChanged:Emit(self, player)
end


--[[
Returns: the name of the room's model
]]
function PlayerRoom.GetModelName(self: Class): string
	return self.model.Name
end

--[[
Parameters: number (a player's user id)
Returns: boolean (whether or not they can access this room (they are the owner or a guest and the owner is online))
]]
function PlayerRoom.CanAccess(self: Class, userId: number): boolean
	return self.playerId == userId or ((not not self.player) and (not not table.find(self.guests, userId)))
end

--[[
Parameters: number (the user id of the player to get the rooms they can access)
Returns: {PlayerRoom} (an array of all the rooms the player can access (they own it or are a guest in it))
]]
function PlayerRoom.GetPlayerAccessableRooms(userId: number): {Class}
	local rooms = {}
	PlayerRoom.ForEachRoom(function(room)
		if room:CanAccess(userId) then
			table.insert(rooms, room)
		end
	end)
	return rooms
end

--[[
Parameters: Player (the player to find the room of)
Returns: PlayerRoom (the player's room)
]]
function PlayerRoom.GetPlayerRoom(player: Player): Class?
	for _, playerRoom in PlayerRoom.PlayerRooms do
		if playerRoom.playerId == player.UserId then
			return playerRoom :: Class
		end
	end
	
	return nil
end

--[[
Parameters: number (the userId to find the room of)
Returns: PlayerRoom (the player's room)
]]
function PlayerRoom.GetPlayerIdRoom(playerId: number): Class?
	for _, playerRoom in PlayerRoom.PlayerRooms do
		if playerRoom.playerId == playerId then
			return playerRoom :: Class
		end
	end
	
	return nil
end

--[[
Returns: A JSON friendly version of this object with all the methods removed
]]
function PlayerRoom.Serialize(self: Class): ClientPlayerRoom.Serialization
	local serialization = Room.Serialize(self) :: ClientPlayerRoom.Serialization
	serialization.player = self.player
	serialization.playerId = self.playerId
	return serialization
end

--[[
Parameters: string (the name of the model)
Returns: PlayerRoom (the room with a model with the provided name if it exists)
]]
function PlayerRoom.GetRoomByModelName(name: string): Class?
	for _, room in PlayerRoom.PlayerRooms do
		if room.model.Name == name then
			return room :: Class
		end
	end
	
	return nil
end

--[[
Parameters: model (the model of the room)
Returns: PlayerRoom (the room with the provided model if it exists)
]]
function PlayerRoom.GetRoomByModel(model: Model): Class?
	for _, room in PlayerRoom.PlayerRooms do
		if room.model :: Model == model then
			return room :: Class
		end
	end
	
	return nil
end

--[[
Parameters: callback(room) (the callback to run for each room)
]]
function PlayerRoom.ForEachRoom(callback: (Class) -> ())
	for _, room in PlayerRoom.PlayerRooms do
		callback(room :: Class)
	end
end

Players.PlayerAdded:Connect(function(plr)
	local room = PlayerRoom.GetPlayerIdRoom(plr.UserId)
	
	if not room then
		return
	end
	
	room:_setPlayer(plr)
end)

Players.PlayerRemoving:Connect(function(plr)
	local room = PlayerRoom.GetPlayerRoom(plr)

	if not room then
		return
	end

	room:_setPlayer(nil)
end)

return PlayerRoom