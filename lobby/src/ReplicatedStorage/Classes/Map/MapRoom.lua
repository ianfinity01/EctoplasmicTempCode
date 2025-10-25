--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ParentClass = require(ReplicatedStorage.Classes.Map.Room)

local MapRoom = {}
MapRoom.__index = MapRoom
MapRoom.Rooms = {} :: {Class}
MapRoom.RoomLoaded = EventEmitter.new()
setmetatable(MapRoom, ParentClass)

export type Class = typeof(setmetatable({}::{
	model: RoomModel,
	changed: EventEmitter.Class<>,
}, MapRoom)) & ParentClass.Class
export type RoomModel = Folder & {
	Hitboxes: Folder
}
export type Serialization = {

} & ParentClass.Serialization

function MapRoom.new(serialization: Serialization): Class
	local self = setmetatable({}, MapRoom) :: Class
	self:_init(serialization)

	return self
end

function MapRoom.LoadSerialization(self: Class, serialization: Serialization)
	self.model = serialization.model :: RoomModel
	self.floor = serialization.floor
	local prts = {}
	for _, prt in self.model.Hitboxes:GetChildren() do
		if prt:IsA("BasePart") then
			table.insert(prts, prt)
		end
	end
	self.boundingBoxes = prts

	self.changed:Emit()
end

function MapRoom._init(self: Class, serialization: Serialization)
	ParentClass._init(self, serialization.boundingBoxes, serialization.model, serialization.floor)

	self.changed = EventEmitter.new()
	table.insert(MapRoom.Rooms, self)

	self:LoadSerialization(serialization)

	MapRoom.RoomLoaded:Fire(self)
end

function MapRoom.GetRoomByModel(model: Model|Folder): Class?
	for _, room in MapRoom.Rooms do
		if room.model :: Model|Folder == model then
			return room
		end
	end

	return nil
end

function MapRoom.GetRoomByModelOrWait(model: Model|Folder): Class
	while not MapRoom.GetRoomByModel(model) do
		MapRoom.RoomLoaded:Wait()
	end

	return MapRoom.GetRoomByModel(model) :: Class
end


function MapRoom.GetRoomByModelName(name: string): Class?
	for _, room in MapRoom.Rooms do
		if room.model.Name == name then
			return room
		end
	end

	return nil
end

return MapRoom