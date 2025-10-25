--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)

-- MODULES
local IsPointInBox = require(ReplicatedStorage.Modules.IsPointInBox)

local Room = {}
Room.__index = Room
Room.DefaultRoom = nil :: Class?
Room.Rooms = {} :: {[Model|Folder]: Class}
setmetatable(Room, ParentClass)

export type Class = typeof(setmetatable({}::{
	boundingBoxes: {BasePart},
	model: Model|Folder,
	floor: number
}, Room)) & ParentClass.Class

export type Serialization = {
	boundingBoxes: {BasePart},
	model: Model|Folder,
	floor: number
}

function Room.new(boundingBox: BasePart | {BasePart}, model: Model|Folder, floor: number): Class
	local self = setmetatable({}, Room) :: Class
	self:_init(boundingBox, model, floor)
	
	return self
end

function Room._init(self: Class, boundingBox: BasePart | {BasePart}, model: Model|Folder, floor: number)
	ParentClass._init(self)
	
	if typeof(boundingBox) ~= "table" then
		boundingBox = {boundingBox}
	end
	self.boundingBoxes = boundingBox :: {BasePart}
	self.model = model
	self.floor = floor
	
	Room.Rooms[model] = self
end

function Room.GetRoomByModel(self: Class, model: Model|Folder): Class?
	return Room.Rooms[model]
end

--[[
Parameters: Vector3 (the point to check if is in the room),
Returns: Boolean (true if the point is in the room, false if not)
]]
function Room.IsPointInRoom(self: Class, point: Vector3): boolean
	local isIn = false
	for _, box in self.boundingBoxes do
		if IsPointInBox(point, box.CFrame, box.Size) then
			isIn = true
			break
		end
	end
	return isIn
end

--[[
Parameters: Model (the character to check if is in the room),
Returns: Boolean (true if the character is in the room, false if not)
]]
function Room.IsCharacterInRoom(self: Class, character: Model): boolean
	local root: BasePart? = character:FindFirstChild("HumanoidRootPart") :: BasePart
	if not root then
		return false
	end
	
	return self:IsPointInRoom(root.Position)
end

--[[
Parameters: Player (the player to check if is in the room),
Returns: Boolean (true if the player is in the room, false if not)
]]
function Room.IsPlayerInRoom(self: Class, player: Player): boolean
	if not player.Character then
		return false
	end

	return self:IsCharacterInRoom(player.Character)
end

--[[
Returns: {Player} (the player that are in this room)
]]
function Room.GetPlayersInRoom(self: Class): {Player}
	local players = {}
	
	for _, player in Players:GetPlayers() do
		if self:IsPlayerInRoom(player) then
			table.insert(players, player)
		end
	end
	
	return players
end

--[[
Parameters: Player (the player to get the room they are in),
Returns: Room (the room the player is in, nil if not found)
]]
function Room.GetRoomPlayerIsIn(player: Player): Class?
	for _, room in Room.Rooms do
		if room:IsPlayerInRoom(player) then
			return room
		end
	end
	
	return Room.DefaultRoom
end

--[[
Parameters: Player (the player to get the room they are in),
Returns: Room (the room the player is in, nil if not found)
]]
function Room.GetRoomPointIsIn(point: Vector3): Class?
	for _, room in Room.Rooms do
		if room:IsPointInRoom(point) then
			return room
		end
	end

	return Room.DefaultRoom
end

--[[
Parameters: Room (the room to set as default)
]]
function Room.SetDefaultRoom(room: Class)
	Room.DefaultRoom = room	
end

--[[
Returns: A JSON friendly version of this object with all the methods removed
]]
function Room.Serialize(self: Class): Serialization
	return {
		boundingBoxes = self.boundingBoxes,
		model = self.model,
		floor = self.floor
	}
end

return Room