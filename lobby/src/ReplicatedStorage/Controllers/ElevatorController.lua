--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local IsPointInBox = require(ReplicatedStorage.Modules.IsPointInBox)
local Enums = require(ReplicatedStorage.Enums)

-- CONSTANTS
local player = Players.LocalPlayer
local Elevator = game.Workspace.Rooms.Hallway.Elevator
local Animator = Elevator.AnimationController.Animator
local DoorHitbox = Elevator.DoorHitbox
local Assets = ReplicatedStorage.Assets
local ElevatorAnims = Assets.Animations.Elevator

-- CLASSES
local Speaker = require(ReplicatedStorage.Classes.Map.Speaker)

-- INITIALIZATION


-- CONTROLLER DEF
local ElevatorController = {
	Name = "ElevatorController",
	ForceClosed = false,
	RegularState = false,
	CurrentState = false,
	Config = {
		DingSound = "rbxassetid://18743596618"
	}
}

-- TYPE DEF
export type Controller = typeof(ElevatorController) & {Speaker: Speaker.Class}

function ElevatorController.KnitStart(self: Controller)
	pcall(function()
		ContentProvider:PreloadAsync({ElevatorAnims.Open, ElevatorAnims.Opened, ElevatorAnims.Close})
	end)
	
	self.Speaker = Speaker.new(Elevator.DirectionDisplay, "ElevatorSpeaker")
	
	local ElevatorService = Knit.GetService("ElevatorService")
	
	ElevatorService.Use:Connect(function()
		self.ForceClosed = true
		if player.Character then
			local root = player.Character:FindFirstChild("HumanoidRootPart")
			if root then
				root.Anchored = true
			end
		end
	end)
	
	ElevatorService.ElevatorState:Observe(function(value)
		if value and self.RegularState ~= true then
			self:PlayDing()
		end
		self.RegularState = not not value
		if value == 1 then
			Elevator.UpArrow.Material = Enum.Material.Neon
			Elevator.UpArrow.Color = Color3.fromRGB(248, 161, 161)
			Elevator.DownArrow.Material = Enum.Material.Plastic
			Elevator.DownArrow.Color = Color3.new(1,1,1)
		elseif value == -1 then
			Elevator.DownArrow.Material = Enum.Material.Neon
			Elevator.DownArrow.Color = Color3.fromRGB(248, 161, 161)
			Elevator.UpArrow.Material = Enum.Material.Plastic
			Elevator.UpArrow.Color = Color3.new(1,1,1)
		else
			Elevator.DownArrow.Material = Enum.Material.Plastic
			Elevator.DownArrow.Color = Color3.new(1,1,1)
			Elevator.UpArrow.Material = Enum.Material.Plastic
			Elevator.UpArrow.Color = Color3.new(1,1,1)
		end
	end)
	
	local openAnim = Animator:LoadAnimation(ElevatorAnims.Opened)
	
	task.spawn(function()
		self.CurrentState = false
		while true do
			repeat task.wait() until self.CurrentState ~= self:GetTargetState()
			self.CurrentState = self:GetTargetState()
			DoorHitbox.CanCollide = true
			DoorHitbox.CanQuery = true
			local anim = Animator:LoadAnimation(self.CurrentState and ElevatorAnims.Open or ElevatorAnims.Close)
			anim:Play(0)
			if not self.CurrentState then
				task.wait(0.3)
				openAnim:Stop(0)
			end
			
			if self.CurrentState then
				task.wait(anim.Length - 0.1)
				openAnim:Play(0)
			end
			DoorHitbox.CanCollide = not self.CurrentState
			DoorHitbox.CanQuery = not self.CurrentState
			if anim.IsPlaying then
				anim.Stopped:Wait()
			end
		end
	end)
	
	self:PlayDing()
end

function ElevatorController.PlayDing(self: Controller)
	local player = Instance.new("AudioPlayer", Elevator.DirectionDisplay)
	player.AssetId = ElevatorController.Config.DingSound
	player:Play()
	self.Speaker:AddInput(player)
	player.Ended:Once(function()
		player:Destroy()
	end)
end

function ElevatorController.GetTargetState(self: Controller): boolean
	if self.ForceClosed then
		return false
	end
	
	return self.RegularState or self:IsInElevator(self.CurrentState)
end

function ElevatorController.IsInElevator(self: Controller, large: boolean): boolean
	local char = player.Character
	if not char then
		return false
	end

	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart
	if not root then
		return false
	end
	
	local box = large and Elevator.BoundingBoxLarge or Elevator.BoundingBox
	
	return IsPointInBox(root.Position, box.CFrame, box.Size)
end

return ElevatorController