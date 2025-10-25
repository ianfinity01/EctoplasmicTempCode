--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService("RunService")
local HTTPService = game:GetService("HttpService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil = require(ReplicatedStorage.Enums.Util)
local Room = require(ReplicatedStorage.Classes.Room)

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local Room = require(ReplicatedStorage.Classes.Room)
local EventEmitter = require(ReplicatedStorage.Classes.EventEmitter)

-- CONTROLLERS
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)

-- CONSTANTS
local soundCastParams = RaycastParams.new()
soundCastParams.FilterType = Enum.RaycastFilterType.Exclude
soundCastParams.IgnoreWater = true
soundCastParams.CollisionGroup = "Sound"

local Sound = {}
Sound.__index = Sound
Sound.Sounds = {} :: {[string]: Class}
Sound.SoundCreated = EventEmitter.new() :: EventEmitter.Class<Class>
Sound.SoundDestroyed = EventEmitter.new() :: EventEmitter.Class<Class>

Sound.Config = {
	RoomMuffle = 20,
	FloorMuffle = 35,
	RoomVolume = 0.8,
	FloorVolume = 0.6,
	UpdateTime = 0.2
}

setmetatable(Sound, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	source: Instance,
	_volWire: Wire,
	_vol: AudioFader,
	_muffleWire: Wire,
	_muffle: AudioEqualizer,
	_speakerWire: Wire,
	_speaker: AudioEmitter,
	_frameConn: RBXScriptConnection,
	_destroyConn: RBXScriptConnection,
	realm: Enums.Realm,
	group: Enums.SoundGroup,
	uuid: string
}, Sound)) & ParentClass.Class

export type Serialization = {
	source: Instance,
	realm: Enums.Realm,
	group: Enums.SoundGroup,
	uuid: string
}

function Sound.new(source: Instance, group: Enums.SoundGroup?, realm: Enums.Realm?, uuid: string?): Class
	local self = setmetatable({}, Sound) :: Class
	self:_init(source, group, realm, uuid)

	return self
end

function Sound._init(self: Class, source: Instance, group: Enums.SoundGroup?, realm: Enums.Realm?, uuid: string?)	
	self.source = source

	self.realm = realm or Enums.Realm.Alive
	self.group = group or Enums.SoundGroup.Master
	self.uuid = uuid or HTTPService:GenerateGUID(false)
	
	if Sound.Sounds[self.uuid] then
		error("Multiple sounds with the same uuid!")
	end
	
	ParentClass._init(self)
	
	if RunService:IsClient() then
		self._speaker = Instance.new("AudioEmitter", self.source.Parent)
		self._speaker.AudioInteractionGroup = EnumUtil.GetItemName(Enums.Realm, self.realm)
		
		self._vol = Instance.new("AudioFader", self._speaker)
		self._volWire = Instance.new("Wire", self._speaker)
		self._volWire.Name = "FaderWire"
		self._volWire.SourceInstance = self.source
		self._volWire.TargetInstance = self._vol
		
		self._muffle = Instance.new("AudioEqualizer", self._vol)
		self._muffle.Bypass = true
		self._muffleWire = Instance.new("Wire", self._vol)
		self._muffleWire.Name = "MuffleWire"
		self._muffleWire.SourceInstance = self._vol
		self._muffleWire.TargetInstance = self._muffle
		
		self._speakerWire = Instance.new("Wire", self._muffle)
		self._speakerWire.Name = "OUT"
		self._speakerWire.SourceInstance = self._muffle
		self._speakerWire.TargetInstance = self._speaker
		
		self:Update()
	
		local clock = Sound.Config.UpdateTime
		self._frameConn = RunService.RenderStepped:Connect(function(dt)
			if not self.source.Parent then
				self:Destroy()
				return
			end
			
			clock -= dt
			if clock <= 0 then
				clock = math.max(0, clock + Sound.Config.UpdateTime)
				self:Update()
			end
		end)
	end
	
	self._destroyConn = self.source.Destroying:Connect(function()
		self:Destroy()
	end)
	
	Sound.Sounds[self.uuid] = self
	
	Sound.SoundCreated:Fire(self)
end

function Sound.LoadFromSerialized(serialized: Serialization): Class
	return Sound.new(serialized.source, serialized.group, serialized.realm, serialized.uuid)
end

function Sound.Update(self: Class)	
	if not RunService:IsClient() then
		return
	end
	
	self._speaker.AudioInteractionGroup = EnumUtil.GetItemName(Enums.Realm, self.realm)
	
	local camPos = game.Workspace.CurrentCamera.CFrame.Position
	local fromPos
	local parent = self.source.Parent
	if parent then
		if parent:IsA("Attachment") then
			fromPos = parent.WorldPosition
		elseif parent:IsA("PVInstance") then
			fromPos = parent:GetPivot().Position
		elseif parent:IsA("Camera") then
			fromPos = parent.CFrame.Position
		end
	end
	
	if not parent or not fromPos then
		self:DisableMuffle()
		self._vol.Volume = 0
		return
	end
	
	soundCastParams.FilterDescendantsInstances = {parent}
	local result = game.Workspace:Raycast(fromPos, camPos - fromPos, soundCastParams)
	
	local playerSettings = SettingsController:GetSettings()
	local volumes = playerSettings:Get(Enums.SettingsKey.Volumes)
	local groupVolume = volumes[self.group]
	
	if not result or not result.Instance then
		self._vol.Volume = groupVolume
		self:DisableMuffle()
	else
		local camRoom = Room.GetRoomPointIsIn(camPos)
		local sourceRoom = Room.GetRoomPointIsIn(fromPos)
		
		if camRoom == sourceRoom then
			self._vol.Volume = groupVolume
			self:DisableMuffle()
		else
			if camRoom and sourceRoom and camRoom.floor == sourceRoom.floor then
				self._vol.Volume = Sound.Config.RoomVolume * groupVolume
				self:RoomMuffle()
			else
				self._vol.Volume = Sound.Config.RoomVolume * groupVolume
				self:FloorMuffle()
			end
		end
	end
end

function Sound.DisableMuffle(self: Class)
	if not RunService:IsClient() then
		return
	end
	self._muffle.Bypass = true
end

function Sound.RoomMuffle(self: Class)
	if not RunService:IsClient() then
		return
	end
	self._muffle.Bypass = false
	self._muffle.HighGain = -Sound.Config.RoomMuffle
	self._muffle.MidGain = -Sound.Config.RoomMuffle
end

function Sound.FloorMuffle(self: Class)
	if not RunService:IsClient() then
		return
	end
	self._muffle.Bypass = false
	self._muffle.HighGain = -Sound.Config.FloorMuffle
	self._muffle.MidGain = -Sound.Config.FloorMuffle
end

function Sound.Serialize(self: Class): Serialization
	return {
		source = self.source,
		group = self.group,
		realm = self.realm,
		uuid = self.uuid
	}
end

function Sound.Destroy(self: Class)
	if RunService:IsClient() then
		self._volWire:Destroy()
		self._speakerWire:Destroy()
		self._muffleWire:Destroy()
		self._muffle:Destroy()
		self._vol:Destroy()
		self._speaker:Destroy()
		self._frameConn:Disconnect()
	end
	
	self._destroyConn:Disconnect()
	
	if Sound.Sounds[self.uuid] == self then
		Sound.Sounds[self.uuid] = nil
		Sound.SoundDestroyed:Fire(self)
	end
end

return Sound