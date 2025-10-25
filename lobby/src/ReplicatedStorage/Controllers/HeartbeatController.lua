--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Enums = require(ReplicatedStorage.Enums)
local ModifierManager = require(ReplicatedStorage.Classes.Util.ModifierManager)

-- CONSTANTS
local player = Players.LocalPlayer
local GUI = player.PlayerGui:WaitForChild("Heartbeat")

-- CONTROLLERS
local CameraController = require(ReplicatedStorage.Controllers.CameraController)

-- INITIALIZATION


-- CONTROLLER DEF
local HeartbeatController = {
	Name = "HeartbeatController",
	FOV = CameraController.FOV:AddModifier(1, Enums.ModifierType.Multiply),
	Strength = ModifierManager.new(0),
	Config = {
		VeinsTransparency = 0.85,
		VignetteTransparency = 0,
		BeatVol = 0.7,
		MaxRate = 1.5,
		MinRate = 0.5,
		FOVChange = 0.8
	}
}

-- TYPE DEF
export type Controller = typeof(HeartbeatController)

function HeartbeatController.KnitStart(self: Controller)
	local t = 0
	
	RunService.RenderStepped:Connect(function(dt: number)
		if self.Strength:GetValue() == 0 then
			t = 0
			GUI.Vignette.ImageTransparency = 1
			GUI.Veins.ImageTransparency = 1
			return
		end
		
		local strength = math.clamp(self.Strength:GetValue(), 0, 1)
		local rate = (self.Config.MaxRate - self.Config.MinRate)*strength + self.Config.MinRate
		
		local delta = dt*rate
		t += delta
		
		local pos = t%1
		local lastPos = pos - delta
		
		GUI.HeartBeat.Volume = self.Config.BeatVol * strength
		GUI.HeartBeat.PlaybackSpeed = (rate + 0.2)*GUI.HeartBeat.TimeLength
		if pos > 0 and lastPos <= 0 then
			GUI.HeartBeat:Play()
		end
		
		GUI.Vignette.ImageTransparency = (self.Config.VignetteTransparency - 1) * strength + 1
		GUI.Veins.ImageTransparency = (self.Config.VeinsTransparency - 1) * strength + 1
		
		local FOVAlpha: number
		if pos < 0.33 then
			FOVAlpha = (1 - pos/0.33)*0.5 + 0.5
		else
			FOVAlpha = (1 - (pos - 0.33)/0.66)*0.75
		end
		self.FOV:SetValue((self.Config.FOVChange - 1)*FOVAlpha*strength + 1)
	end)
end

return HeartbeatController