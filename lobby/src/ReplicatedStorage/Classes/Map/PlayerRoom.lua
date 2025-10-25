--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ParentClass = require(ReplicatedStorage.Classes.Map.Room)

local PlayerRoom = {}
PlayerRoom.__index = PlayerRoom
PlayerRoom.PlayerRooms = {} :: {Class}
PlayerRoom.MAX_GUESTS = 9
PlayerRoom.RoomLoaded = EventEmitter.new()
setmetatable(PlayerRoom, ParentClass)

export type Class = typeof(setmetatable({}::{
	model: RoomModel,
	_cullFolder: Folder,
	player: Player?,
	playerId: number?,
	changed: EventEmitter.Class<>,
	access: boolean?,
	accessChanged: EventEmitter.Class<boolean>,
	_appearance: SurfaceAppearance
}, PlayerRoom)) & ParentClass.Class
export type RoomModel = Model & {
	Plaque: Model & {
		Main: BasePart & {
			Surface: SurfaceGui & {
				RoomNumber: TextLabel,
				Username: TextLabel,
				Title: TextLabel
			}
		}
	},
	Pot1: Model & {
		Plant: MeshPart
	},
	Pot2: Model & {
		Plant: MeshPart
	},
	FrontDoor: {
		GreenLight: BasePart,
		RedLight: BasePart
	},
	ExitRoot: BasePart,
	Screen: Model & {
		Screen: MeshPart,
		ScreenInteract: BasePart,
		Cam: BasePart
	},
	Desk: Model & {
		Drawer: Model & {
			Interact: BasePart
		}
	},
	Laptop: Model & {
		Interact: BasePart,
		Screen: BasePart
	},
	OfficeChair: Model & {
		OfficeSeat: BasePart
	}
}
export type Serialization = {
	player: Player?,
	playerId: number?,
} & ParentClass.Serialization

function PlayerRoom.new(serialization: Serialization): Class
	local self = setmetatable({}, PlayerRoom) :: Class
	self:_init(serialization)
	
	return self
end

function PlayerRoom.LoadSerialization(self: Class, serialization: Serialization)
	self.boundingBoxes = serialization.boundingBoxes
	self.model = serialization.model :: RoomModel
	self._cullFolder = ReplicatedStorage.CulledRooms[self.model.Name]
	self.player = serialization.player
	self.playerId = serialization.playerId
	
	self.changed:Emit()
end

function PlayerRoom._init(self: Class, serialization: Serialization)
	ParentClass._init(self, serialization.boundingBoxes, serialization.model, serialization.floor)
	
	self.changed = EventEmitter.new()
	self.accessChanged = EventEmitter.new()
	self.access = nil
	table.insert(PlayerRoom.PlayerRooms, self)
	
	self:LoadSerialization(serialization)
	local apperance = self.model.FrontDoor.GreenLight:FindFirstChildWhichIsA("SurfaceAppearance")
	
	if not apperance then
		error("INCORRECT ROOM FORMAT")
	end
	
	self._appearance = apperance:Clone()
	
	PlayerRoom.RoomLoaded:Fire(self)
end

function PlayerRoom.SetAccess(self: Class, access: boolean)
	if self.access == access then
		return
	end
	
	self.access = access
	
	local onLight = access and self.model.FrontDoor.GreenLight or self.model.FrontDoor.RedLight
	local offLight = access and self.model.FrontDoor.RedLight or self.model.FrontDoor.GreenLight
	
	local appearance: SurfaceAppearance? = onLight:FindFirstChildWhichIsA("SurfaceAppearance") -- make on light glow
	if appearance then
		appearance.Parent = nil
	end
	
	appearance = offLight:FindFirstChildWhichIsA("SurfaceAppearance") -- make off light stop glowing
	if not appearance then
		local newAppearance = self._appearance:Clone()
		newAppearance.Parent = offLight
	end
	
	self.accessChanged:Emit(access)
end

function PlayerRoom.Cull(self: Class)
	local env = self.model:FindFirstChild("Environment")
	local lights = self.model:FindFirstChild("Lights")
	local props = self.model:FindFirstChild("Props")
	
	if env then
		env.Parent = self._cullFolder
	end
	if lights then
		lights.Parent = self._cullFolder
	end
	if props then
		props.Parent = self._cullFolder
	end
end

function PlayerRoom.UnCull(self: Class)
	local env = self._cullFolder:FindFirstChild("Environment")
	local lights = self._cullFolder:FindFirstChild("Lights")
	local props = self._cullFolder:FindFirstChild("Props")

	if env then
		env.Parent = self.model
	end
	if lights then
		lights.Parent = self.model
	end
	if props then
		props.Parent = self.model
	end
end

function PlayerRoom.GetRoomByModel(model: Model|Folder): Class?
	for _, room in PlayerRoom.PlayerRooms do
		if room.model :: Model|Folder == model then
			return room
		end
	end
	
	return nil
end

function PlayerRoom.GetRoomByModelOrWait(model: Model|Folder): Class
	while not PlayerRoom.GetRoomByModel(model) do
		PlayerRoom.RoomLoaded:Wait()
	end

	return PlayerRoom.GetRoomByModel(model) :: Class
end


function PlayerRoom.GetRoomByModelName(name: string): Class?
	for _, room in PlayerRoom.PlayerRooms do
		if room.model.Name == name then
			return room
		end
	end

	return nil
end

function PlayerRoom.GetRoomByPlayerId(id: number): Class?
	for _, room in PlayerRoom.PlayerRooms do
		if room.playerId == id then
			return room
		end
	end

	return nil
end

function PlayerRoom.GetAccessableRooms(): {Class}
	local ret = {}
	
	for _, room in PlayerRoom.PlayerRooms do
		if room.access then
			table.insert(ret, room)
		end
	end
	
	return ret
end

return PlayerRoom