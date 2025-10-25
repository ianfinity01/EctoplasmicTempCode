--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil = require(ReplicatedStorage.Enums.Util)

-- CLASSES
local Speaker = require(ReplicatedStorage.Classes.Map.Speaker)

-- CONSTANTS
local player = Players.LocalPlayer

-- INITIALIZATION


-- CONTROLLER DEF
local SoundController = {
	Name = "SoundController",
	Config = {
		AliveRealmOutsideMuffle = 20,
		AliveRealmOutsideVolume = 0.75,
	}
}

-- TYPE DEF
export type Controller = typeof(SoundController)

function SoundController.KnitStart(self: Controller)
	local listener = Instance.new("AudioListener", game.Workspace.CurrentCamera)
	local out = Instance.new("AudioDeviceOutput", player)
	local wire = Instance.new("Wire", listener)
	wire.SourceInstance = listener
	wire.TargetInstance = out
	
	local aliveListener = Instance.new("AudioListener", game.Workspace.CurrentCamera)
	aliveListener.AudioInteractionGroup = EnumUtil.GetItemName(Enums.Realm, Enums.Realm.Alive)
	local aliveVol = Instance.new("AudioFader", aliveListener)
	aliveVol.Volume = self.Config.AliveRealmOutsideVolume
	local aliveMuffle = Instance.new("AudioEqualizer", aliveVol)
	aliveMuffle.HighGain = -self.Config.AliveRealmOutsideMuffle
	aliveMuffle.MidGain = -self.Config.AliveRealmOutsideMuffle
	
	local wire = Instance.new("Wire", aliveListener)
	wire.SourceInstance = aliveListener
	wire.TargetInstance = aliveVol
	wire = Instance.new("Wire", aliveVol)
	wire.SourceInstance = aliveVol
	wire.TargetInstance = aliveMuffle
	wire = Instance.new("Wire", aliveMuffle)
	wire.SourceInstance = aliveMuffle
	wire.TargetInstance = out
	
	local spiritListener = Instance.new("AudioListener", game.Workspace.CurrentCamera)
	spiritListener.AudioInteractionGroup = EnumUtil.GetItemName(Enums.Realm, Enums.Realm.Spirit)
	local spiritMute = Instance.new("AudioFader", aliveListener)
	spiritMute.Volume = 0
	
	local wire = Instance.new("Wire", spiritListener)
	wire.SourceInstance = spiritListener
	wire.TargetInstance = spiritMute
	wire = Instance.new("Wire", spiritMute)
	wire.SourceInstance = spiritMute
	wire.TargetInstance = out
	
	local RealmService = Knit.GetService("RealmService")
	RealmService.CurrentRealm:Observe(function(realm: Enums.Realm)
		if realm == Enums.Realm.Spirit then
			spiritMute.Bypass = true
			aliveMuffle.Bypass = false
			aliveVol.Bypass = false
		else
			spiritMute.Bypass = false
			aliveMuffle.Bypass = true
			aliveVol.Bypass = true
		end
	end)
	
	task.spawn(function()
		local SoundService = Knit.GetService("SoundService")
		local speakers, retrievedTick = SoundService:RetrieveSpeakers():expect()
		
		for _, speakerDat in speakers do
			self:_replicateSpeaker(speakerDat.serialized, speakerDat.inputs)
		end
		
		SoundService.SpeakerCreated:Connect(function(speaker: Speaker.Serialization, inputs: {Instance?}, createdTick: number)
			if createdTick < retrievedTick then
				return
			end
			self:_replicateSpeaker(speaker, inputs)
		end)
		SoundService.SpeakerDestroyed:Connect(function(uuid: string, destroyedTick: number)
			if destroyedTick < retrievedTick then
				return
			end
			self:_replicateDestroy(uuid)
		end)
		SoundService.SpeakerChanged:Connect(function(speaker: Speaker.Serialization, changedTick: number)
			if changedTick < retrievedTick then
				return
			end
			self:_replicateChange(speaker)
		end)
		SoundService.InputAdded:Connect(function(uuid: string, input: Instance?, addTick: number)
			if addTick < retrievedTick then
				return
			end
			if not input then
				return
			end
			
			self:_replicateConnect(uuid, input)
		end)
		SoundService.InputRemoved:Connect(function(uuid: string, input: Instance?, removeTick: number)
			if removeTick < retrievedTick then
				return
			end
			if not input then
				return
			end
			
			self:_replicateDisconnect(uuid, input)
		end)
	end)
end

function SoundController._replicateConnect(self: Controller, uuid: string, input: Instance)
	local speaker = Speaker.Speakers[uuid]
	if speaker then
		speaker:AddInput(input)
	else
		warn("Tried to replicate an input for a speaker that doesnt exist.")
	end
end

function SoundController._replicateDisconnect(self: Controller, uuid: string, input: Instance)
	local speaker = Speaker.Speakers[uuid]
	if speaker then
		speaker:AddInput(input)
	else
		warn("Tried to replicate an input disconnect for a speaker that doesnt exist.")
	end
end

function SoundController._replicateSpeaker(self: Controller, speaker: Speaker.Serialization, inputs: {Instance?})
	if not Speaker.Speakers[speaker.uuid] then
		local speaker = Speaker.LoadFromSerialized(speaker)
		for _, input in inputs do
			if not input then continue end
			speaker:AddInput(input)
		end
	end
end

function SoundController._replicateDestroy(self: Controller, uuid: string)
	local speaker = Speaker.Speakers[uuid]
	if speaker then
		speaker:Destroy()
	end
end

function SoundController._replicateChange(self: Controller, serialized: Speaker.Serialization)
	local speaker = Speaker.Speakers[serialized.uuid]
	if speaker then
		speaker:UpdateFromSerialized(serialized)
	else
		warn("Tried to replicate change for speaker that doesnt exist!")
	end
end

return SoundController