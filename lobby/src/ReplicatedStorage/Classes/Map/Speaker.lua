--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService("RunService")
local HTTPService = game:GetService("HttpService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil = require(ReplicatedStorage.Enums.Util)
local Room = require(ReplicatedStorage.Classes.Map.Room)

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local Room = require(ReplicatedStorage.Classes.Map.Room)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONTROLLERS
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)

-- CONSTANTS
local soundCastParams = RaycastParams.new()
soundCastParams.FilterType = Enum.RaycastFilterType.Exclude
soundCastParams.IgnoreWater = true
soundCastParams.CollisionGroup = "Sound"

local Speaker = {}
Speaker.__index = Speaker
Speaker.Speakers = {} :: {[string]: Class}
Speaker.InstanceSpeakers = {} :: {[Instance]: {Class}}
Speaker.SpeakerCreated = EventEmitter.new() :: EventEmitter.Class<Class>
Speaker.SpeakerDestroyed = EventEmitter.new() :: EventEmitter.Class<Class>
Speaker.SpeakerConnected = EventEmitter.new() :: EventEmitter.Class<Class, Instance>
Speaker.SpeakerDisconnected = EventEmitter.new() :: EventEmitter.Class<Class, Instance>
Speaker.SpeakerChanged = EventEmitter.new() :: EventEmitter.Class<Class>

Speaker.Config = {
	RoomMuffle = 20,
	FloorMuffle = 35,
	RoomVolume = 0.8,
	FloorVolume = 0.6,
	UpdateTime = 0.2
}

setmetatable(Speaker, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_parent: Parent,
	_vol: AudioFader,
	_muffleWire: Wire,
	_muffle: AudioEqualizer,
	_speakerWire: Wire,
	_speaker: AudioEmitter,
	_frameConn: RBXScriptConnection,
	_destroyConn: RBXScriptConnection,
	_realm: Enums.Realm,
	_group: Enums.SoundGroup,
	_uuid: string,
	_inputWires: {[Instance]: Wire},
	_inputDestroyConns: {[Instance]: RBXScriptConnection},
	_name: string,
	_clientMute: boolean,
	_enabled: boolean,
	inputAdded: EventEmitter.Class<Instance>,
	inputRemoved: EventEmitter.Class<Instance>,
	_updateClock: number,
	changed: EventEmitter.Class<>
}, Speaker)) & ParentClass.Class
type Parent = PVInstance | Camera | Attachment

export type Serialization = {
	parent: Parent,
	realm: Enums.Realm,
	group: Enums.SoundGroup,
	uuid: string,
	name: string
}

function Speaker.new(parent: Parent, name: string, group: Enums.SoundGroup?, realm: Enums.Realm?, uuid: string?): Class
	local self = setmetatable({}, Speaker) :: Class
	self:_init(parent, name, group, realm, uuid)

	return self
end

function Speaker._init(self: Class, parent: Parent, name: string, group: Enums.SoundGroup?, realm: Enums.Realm?, uuid: string?)	
	self._parent = parent
	self._name = name

	self._realm = realm or Enums.Realm.Alive
	self._group = group or Enums.SoundGroup.Master
	self._uuid = uuid or HTTPService:GenerateGUID(false)
	self._clientMute = false
	self._enabled = true
	self._updateClock = 0
	
	self.inputAdded = EventEmitter.new()
	self.inputRemoved = EventEmitter.new()
	self.changed = EventEmitter.new()
	
	self._inputWires = {}
	self._inputDestroyConns = {}
	
	if Speaker.Speakers[self._uuid] then
		error("Multiple sounds with the same uuid!")
	end
	
	ParentClass._init(self)
	
	if RunService:IsClient() then
		self._speaker = Instance.new("AudioEmitter", self._parent.Parent)
		self._speaker.AudioInteractionGroup = EnumUtil.GetItemName(Enums.Realm, self._realm)
		self._speaker.Name = self._name
		
		self._vol = Instance.new("AudioFader", self._speaker)
		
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
		
		task.spawn(function()
			self:Update()
		end)
	
		self._updateClock = Speaker.Config.UpdateTime
		self._frameConn = RunService.RenderStepped:Connect(function(dt)			
			self._updateClock -= dt
			if self._updateClock <= 0 then
				self:Update()
			end
		end)
		
		self._destroyConn = self._speaker.Destroying:Connect(function()
			self:Destroy()
		end)
	end
	
	Speaker.Speakers[self._uuid] = self
	
	if not Speaker.InstanceSpeakers[self._parent] then
		Speaker.InstanceSpeakers[self._parent] = {}
	end
	table.insert(Speaker.InstanceSpeakers[self._parent], self)
	
	Speaker.SpeakerCreated:Fire(self)
end

function Speaker.ClientMute(self: Class)
	if not RunService:IsClient() then
		error("Can only set client muted on the client")
	end
	
	self._clientMute = true
	self:Update()
	self.changed:Fire()
	Speaker.SpeakerChanged:Fire(self)
end

function Speaker.Enable(self: Class)
	if not RunService:IsClient() then
		error("Can only set enabled on the client")
	end
	
	if self._enabled then
		return
	end
	
	self._enabled = true
	self:Update()
end

function Speaker.Disable(self: Class)
	if not RunService:IsClient() then
		error("Can only set enabled on the client")
	end
	
	if not self._enabled then
		return
	end
	
	self._enabled = false
end

function Speaker.IsEnabled(self: Class)
	return self._enabled
end

function Speaker.ClientUnmute(self: Class)
	if not RunService:IsClient() then
		error("Can only set client muted on the client")
	end

	self._clientMute = false
	self:Update()
	self.changed:Fire()
	Speaker.SpeakerChanged:Fire(self)
end

function Speaker.IsClientMuted(self: Class)
	return self._clientMute
end

function Speaker.AddInput(self: Class, input: Instance)
	if self._inputWires[input] then
		return
	end
	
	local wire = Instance.new("Wire", self._vol)
	wire.Name = input.Name
	wire.SourceInstance = input
	wire.TargetInstance = self._vol
	self._inputWires[input] = wire
	self._inputDestroyConns[input] = input.Destroying:Connect(function()
		self:DisconnectInput(input)
	end)
	
	self.inputAdded:Fire(input)
	Speaker.SpeakerConnected:Fire(self, input)
end

function Speaker.DisconnectInput(self: Class, input: Instance)
	local wire = self._inputWires[input]
	if not wire then
		return
	end
	
	wire:Destroy()
	
	self._inputWires[input] = nil
	self._inputDestroyConns[input]:Disconnect()
	self._inputDestroyConns[input] = nil
	
	self.inputRemoved:Fire(input)
	Speaker.SpeakerDisconnected:Fire(self, input)
end

function Speaker.GetGroup(self: Class): Enums.SoundGroup
	return self._group
end

function Speaker.SetGroup(self: Class, group: Enums.SoundGroup)
	if self._group == group then
		return
	end
	
	self._group = group
	self:Update()
	self.changed:Fire()
	Speaker.SpeakerChanged:Fire(self)
end

function Speaker.GetRealm(self: Class): Enums.Realm
	return self._group
end

function Speaker.SetRealm(self: Class, realm: Enums.Realm)
	if self._realm == realm then
		return
	end

	self._realm = realm
	self:Update()
	self.changed:Fire()
	Speaker.SpeakerChanged:Fire(self)
end

function Speaker.GetUUID(self: Class): string
	return self._uuid
end

function Speaker.GetParent(self: Class): Parent
	return self._parent
end

function Speaker.SetName(self: Class, name: string)
	if name == self._name then
		return
	end
	
	self._name = name
	if self._speaker then
		self._speaker.Name = name
	end
	self.changed:Fire()
	Speaker.SpeakerChanged:Fire(self)
end

function Speaker.GetName(self: Class): string
	return self._name
end

function Speaker.SetParent(self: Class, parent: Parent)
	if self._parent == parent then
		return
	end
	
	local speakers = Speaker.InstanceSpeakers[self._parent]
	if speakers then
		local ind = table.find(speakers, self)
		if ind then
			table.remove(speakers, ind)
			if #speakers == 0 then
				Speaker.InstanceSpeakers[self._parent] = nil
			end
		end
	end
	
	self._parent = parent
	if self._speaker then
		self._speaker.Parent = self._parent
	end
	
	speakers = Speaker.InstanceSpeakers[self._parent]
	if not speakers then
		speakers = {}
		Speaker.InstanceSpeakers[self._parent] = speakers
	end
	table.insert(speakers, self)
	
	self:Update()
	self.changed:Fire()
	Speaker.SpeakerChanged:Fire(self)
end

function Speaker.LoadFromSerialized(serialized: Serialization): Class
	return Speaker.new(serialized.parent, serialized.name, serialized.group, serialized.realm, serialized.uuid)
end


function Speaker.Update(self: Class)	
	if not RunService:IsClient() then
		return
	end
	
	self._updateClock = Speaker.Config.UpdateTime
	
	if self._clientMute or not self._enabled then
		return
	end
	
	self._speaker.AudioInteractionGroup = EnumUtil.GetItemName(Enums.Realm, self._realm)
	
	local camPos = game.Workspace.CurrentCamera.CFrame.Position
	local fromPos
	if self._parent then
		if self._parent:IsA("Attachment") then
			fromPos = self._parent.WorldPosition
		elseif self._parent:IsA("PVInstance") then
			fromPos = self._parent:GetPivot().Position
		elseif self._parent:IsA("Camera") then
			fromPos = self._parent.CFrame.Position
		end
	end
	
	if not fromPos or self:IsClientMuted() then
		self:DisableMuffle()
		self._vol.Volume = 0
		return
	end
	
	soundCastParams.FilterDescendantsInstances = {self._parent}
	local result = game.Workspace:Raycast(fromPos, camPos - fromPos, soundCastParams)
	
	local playerSettings = SettingsController:GetSettings()
	local volumes = playerSettings:Get(Enums.SettingsKey.Volumes)
	local groupVolume = volumes[self._group]
	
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
				self._vol.Volume = Speaker.Config.RoomVolume * groupVolume
				self:RoomMuffle()
			else
				self._vol.Volume = Speaker.Config.RoomVolume * groupVolume
				self:FloorMuffle()
			end
		end
	end
end

function Speaker.DisableMuffle(self: Class)
	if not RunService:IsClient() then
		return
	end
	self._muffle.Bypass = true
end

function Speaker.RoomMuffle(self: Class)
	if not RunService:IsClient() then
		return
	end
	self._muffle.Bypass = false
	self._muffle.HighGain = -Speaker.Config.RoomMuffle
	self._muffle.MidGain = -Speaker.Config.RoomMuffle
end

function Speaker.FloorMuffle(self: Class)
	if not RunService:IsClient() then
		return
	end
	self._muffle.Bypass = false
	self._muffle.HighGain = -Speaker.Config.FloorMuffle
	self._muffle.MidGain = -Speaker.Config.FloorMuffle
end

function Speaker.UpdateFromSerialized(self: Class, serialized: Serialization)
	self:SetParent(serialized.parent)
	self:SetGroup(serialized.group)
	self:SetRealm(serialized.realm)
	self:SetName(serialized.name)
end

function Speaker.Serialize(self: Class): Serialization
	return {
		parent = self._parent,
		group = self._group,
		realm = self._realm,
		uuid = self._uuid,
		name = self._name
	}
end

function Speaker.GetInputs(self: Class): {Instance}
	local ret = {}
	
	for conn, wire in self._inputWires do
		table.insert(ret, conn)
	end
	
	return ret
end

function Speaker.Destroy(self: Class)
	if RunService:IsClient() then
		self._speakerWire:Destroy()
		self._muffleWire:Destroy()
		self._muffle:Destroy()
		self._vol:Destroy()
		self._speaker:Destroy()
		self._frameConn:Disconnect()
		self._destroyConn:Disconnect()	
	end
	
	self.inputAdded:Destroy()
	self.inputRemoved:Destroy()
	self.changed:Destroy()
	
	local speakers = Speaker.InstanceSpeakers[self._parent]
	if speakers then
		local ind = table.find(speakers, self)
		if ind then
			table.remove(speakers, ind)
			if #speakers == 0 then
				Speaker.InstanceSpeakers[self._parent] = nil
			end
		end
	end

	if Speaker.Speakers[self._uuid] == self then
		Speaker.Speakers[self._uuid] = nil
		Speaker.SpeakerDestroyed:Fire(self)
	end
end

return Speaker