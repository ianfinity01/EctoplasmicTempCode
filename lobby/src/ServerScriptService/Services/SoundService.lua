--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Speaker = require(ReplicatedStorage.Classes.Map.Speaker)

-- CONSTANTS


-- SERVICE DEF
local SoundService = {
	Name = "SoundService",
	Client = {
		SpeakerCreated = Knit.CreateSignal(),
		SpeakerDestroyed = Knit.CreateSignal(),
		SpeakerChanged = Knit.CreateSignal(),
		InputAdded = Knit.CreateSignal(),
		InputRemoved = Knit.CreateSignal()
	},
	
}

-- TYPEDEF
export type Service = typeof(SoundService)

function SoundService.KnitStart(self: Service)
	Speaker.SpeakerCreated:Connect(function(speaker: Speaker.Class)
		self.Client.SpeakerCreated:FireAll(speaker:Serialize(), speaker:GetInputs(), tick())
	end)
	Speaker.SpeakerDestroyed:Connect(function(speaker: Speaker.Class)
		self.Client.SpeakerDestroyed:FireAll(speaker:GetUUID(), tick())
	end)
	Speaker.SpeakerChanged:Connect(function(speaker: Speaker.Class)
		self.Client.SpeakerChanged:FireAll(speaker:Serialize(), tick())
	end)
	Speaker.SpeakerConnected:Connect(function(speaker: Speaker.Class, connection: Instance)
		self.Client.InputAdded:FireAll(speaker:GetUUID(), connection, tick())
	end)
	Speaker.SpeakerDisconnected:Connect(function(speaker: Speaker.Class, connection: Instance)
		self.Client.InputRemoved:FireAll(speaker:GetUUID(), connection, tick())
	end)
end

function SoundService.Client:RetrieveSpeakers(player: Player)
	local speakers = {}
	for i, speaker in Speaker.Speakers do
		speakers[i] = {serialized = (speaker :: Speaker.Class):Serialize(), inputs = (speaker :: Speaker.Class):GetInputs()}
	end
	return speakers, tick()
end

return SoundService