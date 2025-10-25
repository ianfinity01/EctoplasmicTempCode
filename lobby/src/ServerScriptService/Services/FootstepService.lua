--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)
local PlayFootstep = require(ReplicatedStorage.Modules.PlayFootstep)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Speaker = require(ReplicatedStorage.Classes.Map.Speaker)
local WalkBobble = require(ReplicatedStorage.Classes.CameraOffsetters.WalkBobble)

-- CONSTANTS

-- SERVICE DEF
local FootstepService = {
	Name = "FootstepService",
	Client = {
		SpeedChanged = Knit.CreateSignal()
	},
	Config = {
	},
	PlayerSpeeds = {} :: {[Player]: number},
	_characterConns = {} :: {[Player]: RBXScriptConnection},
	_footstepConns = {} :: {[Player]: RBXScriptConnection},
	_playerSpeakers = {} :: {[Player]: Speaker.Class}
}

-- TYPEDEF
export type Service = typeof(FootstepService)

function FootstepService.KnitStart(self: Service)
	self.Client.SpeedChanged:Connect(function(plr: Player, newSpeed: number)
		self:HandleSpeedChange(plr, newSpeed)
	end)
	Players.PlayerRemoving:Connect(function(plr)
		self:PlayerRemoving(plr)
	end)
	
	Players.PlayerAdded:Connect(function(plr)
		self:HandlePlayer(plr)
	end)
	for _, plr in Players:GetPlayers() do
		self:HandlePlayer(plr)
	end
end

function FootstepService.PlayerRemoving(self: Service, player: Player)
	self.PlayerSpeeds[player] = nil
	if self._characterConns[player] then
		self._characterConns[player]:Disconnect()
		self._characterConns[player] = nil
	end
end

function FootstepService.HandlePlayer(self: Service, player: Player)
	if player.Character then
		self:HandleCharacter(player, player.Character)
	end
	
	self._characterConns[player] = player.CharacterAdded:Connect(function(char)
		self:HandleCharacter(player, char)
	end)
end

function FootstepService.HandleCharacter(self: Service, player: Player, character: Model)
	if self._playerSpeakers[player] then
		self._playerSpeakers[player]:Destroy()
		self._playerSpeakers[player] = nil
	end
	if self._footstepConns[player] then
		self._footstepConns[player]:Disconnect()
		self._footstepConns[player] = nil
	end
	
	local root = character:WaitForChild("HumanoidRootPart")
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local footstepAttachment = Instance.new("Attachment", root)
	footstepAttachment.Position = Vector3.new(0, -1.2, 0)
	footstepAttachment.Name = "FootstepAttachment"
	
	task.wait()
	
	local speaker = Speaker.new(footstepAttachment, "ServerFootsteps")
	self._playerSpeakers[player] = speaker
	
	local t = 0
	self._footstepConns[player] = RunService.Heartbeat:Connect(function(dt: number)
		local speed = self:GetPlayerSpeed(player)
		
		local lastT = t
		
		if speed > 0 then
			local delta = dt * math.max(WalkBobble.Config.MinWalkspeed, speed) * WalkBobble.Config.SpeedScale
			t += delta
			if t >= 1 then
				t = t % 1
			end
		else
			local delta = dt * WalkBobble.Config.MinWalkspeed * WalkBobble.Config.SpeedScale
			if t > WalkBobble.Config.StepT then
				t = math.min(1, (t + delta))
				if t == 1 then
					t = 0
				end
			else
				t = math.max(0, (t - delta))
			end
		end
		
		if t >= WalkBobble.Config.StepT and lastT < WalkBobble.Config.StepT then
			self:PlayFootstep(player, speed, footstepAttachment)
		end
		
		if not humanoid.Parent or humanoid.Health <= 0 then
			return
		end
	end)
end

function FootstepService.PlayFootstep(self: Service, player: Player, moveSpeed: number, attach: Attachment)	
	local speaker = self._playerSpeakers[player]
	if not speaker then
		return
	end
	
	local audioPlayer = PlayFootstep(player, moveSpeed, attach)
	if not audioPlayer then
		return
	end
	
	speaker:AddInput(audioPlayer)
	audioPlayer:Play()
	audioPlayer.Ended:Once(function()
		task.wait()
		audioPlayer:Destroy()
	end)
end

function FootstepService.GetPlayerSpeed(self: Service, player: Player): number
	return self.PlayerSpeeds[player] or 0
end

function FootstepService.HandleSpeedChange(self: Service, player: Player, newSpeed: number)
	if player.Parent == Players then
		self.PlayerSpeeds[player] = newSpeed
	end
end

return FootstepService