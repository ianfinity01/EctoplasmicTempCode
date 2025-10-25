--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Enums = require(ReplicatedStorage.Enums)
local GetNumberSequenceValue = require(ReplicatedStorage.Modules.GetNumberSequenceValue)

-- CONSTANTS
local player = Players.LocalPlayer

-- CONTROLLERS
local MovementController = require(ReplicatedStorage.Controllers.MovementController)
local CameraController = require(ReplicatedStorage.Controllers.CameraController)
local HeartbeatController = require(ReplicatedStorage.Controllers.HeartbeatController)

-- CLASSES
local CameraShake = require(ReplicatedStorage.Classes.CameraOffsetters.CameraShake)

-- INITIALIZATION


-- CONTROLLER DEF
local CaffineController = {
	Name = "CaffineController",
	CaffineModifier = MovementController.speed:AddModifier(0, Enums.ModifierType.Add),
	Uncontrollability = CameraController.CameraUncontrollability:AddModifier(0, Enums.ModifierType.Add),
	CameraShake = CameraShake.new(0, 10, 0, 0),
	CameraShake2 = CameraShake.new(0, 0.4, 0, 0),
	Caffination = 0,
	FOV = CameraController.FOV:AddModifier(0, Enums.ModifierType.PostMultAdd),
	Heartbeat = HeartbeatController.Strength:AddModifier(0, Enums.ModifierType.Add)
}
CaffineController.Config = {
	Speed = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, 0),
		NumberSequenceKeypoint.new(0.7, 10),
		NumberSequenceKeypoint.new(1, 12)
	}),
	Uncontrollability = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.35, 0),
		NumberSequenceKeypoint.new(0.6, 0.15),
		NumberSequenceKeypoint.new(1, 0.4)
	}),
	CameraShakeStrength = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.4, 0),
		NumberSequenceKeypoint.new(0.7, 0.1),
		NumberSequenceKeypoint.new(1, 0.3)
	}),
	CameraShake2Strength = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0),
		NumberSequenceKeypoint.new(1, 0.25)
	}),
	HeartbeatStrength = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 0.8),
	}),
	Shake2TiltScale = 100,
	CaffinationUpdateSmoothing = 1.2,
	FOV = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, 0),
		NumberSequenceKeypoint.new(0.6, 25),
		NumberSequenceKeypoint.new(1, 35),
	})
}

-- TYPE DEF
export type Controller = typeof(CaffineController)

function CaffineController.KnitStart(self: Controller)
	CameraController:AddGlobalOffsetter(self.CameraShake)
	CameraController:AddGlobalOffsetter(self.CameraShake2)
	
	local CaffineService = Knit.GetService("CaffineService")

	
	RunService.RenderStepped:Connect(function(dt)
		local targetCaffination = CaffineService.Caffination:Get() or 0
		
		local alpha = 1 - math.exp(-dt / self.Config.CaffinationUpdateSmoothing)
		self.Caffination = (targetCaffination - self.Caffination)*alpha + self.Caffination
		
		self.CaffineModifier:SetValue(GetNumberSequenceValue(self.Config.Speed, self.Caffination) :: number)
		self.Uncontrollability:SetValue(GetNumberSequenceValue(self.Config.Uncontrollability, self.Caffination) :: number)
		self.CameraShake.strength = GetNumberSequenceValue(self.Config.CameraShakeStrength, self.Caffination) :: number
		self.CameraShake2.strength = GetNumberSequenceValue(self.Config.CameraShake2Strength, self.Caffination) :: number
		self.CameraShake2.tiltStrength = self.CameraShake2.strength * self.Config.Shake2TiltScale
		self.FOV:SetValue(GetNumberSequenceValue(self.Config.FOV, self.Caffination) :: number)
		self.Heartbeat:SetValue(GetNumberSequenceValue(self.Config.HeartbeatStrength, self.Caffination) :: number)
	end)
end

return CaffineController