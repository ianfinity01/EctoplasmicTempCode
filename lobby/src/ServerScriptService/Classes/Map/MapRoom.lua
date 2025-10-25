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
local ClientMapRoom = require(ReplicatedStorage.Classes.Map.MapRoom)

local MapRoom = {}
MapRoom.__index = MapRoom

local Room = require(ReplicatedStorage.Classes.Map.Room)
setmetatable(MapRoom, Room)

MapRoom.Rooms = {}

-- TYPEDEF
export type Class = typeof(setmetatable({}::{
	model: ClientMapRoom.RoomModel
}, MapRoom)) & Room.Class


function MapRoom.new(model: ClientMapRoom.RoomModel): Class
	local self = setmetatable({}, MapRoom) :: Class
	self:_init(model)

	return self
end

function MapRoom._init(self: Class, model: ClientMapRoom.RoomModel)
	local boundingBoxes = {}
	for _, prt in model.Hitboxes:GetChildren() do
		if prt:IsA("BasePart") then
			table.insert(boundingBoxes, prt)
		end
	end
	Room._init(self, boundingBoxes, model, model:GetAttribute("Floor") or 0)
	
	table.insert(MapRoom.Rooms, self)
end

--[[
Returns: the name of the room's model
]]
function MapRoom.GetModelName(self: Class): string
	return self.model.Name
end

--[[
Returns: A JSON friendly version of this object with all the methods removed
]]
function MapRoom.Serialize(self: Class): ClientMapRoom.Serialization
	local serialization = Room.Serialize(self) :: ClientMapRoom.Serialization
	return serialization
end

--[[
Parameters: string (the name of the model)
Returns: PlayerRoom (the room with a model with the provided name if it exists)
]]
function MapRoom.GetRoomByModelName(name: string): Class?
	for _, room in MapRoom.Rooms do
		if room.model.Name == name then
			return room
		end
	end
	
	return nil
end

--[[
Parameters: model (the model of the room)
Returns: PlayerRoom (the room with the provided model if it exists)
]]
function MapRoom.GetRoomByModel(model: Model | Folder): Class?
	for _, room in MapRoom.Rooms do
		if room.model :: Model == model then
			return room
		end
	end
	
	return nil
end

--[[
Parameters: callback(room) (the callback to run for each room)
]]
function MapRoom.ForEachRoom(callback: (Class) -> ())
	for _, room in MapRoom.Rooms do
		callback(room)
	end
end

return MapRoom