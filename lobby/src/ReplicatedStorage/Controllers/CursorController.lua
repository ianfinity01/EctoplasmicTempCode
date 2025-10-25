--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CONSTANTS
local player = Players.LocalPlayer
local playerGui = player.PlayerGui
local gui = playerGui:WaitForChild("Cursor")
local stroke = gui:WaitForChild("Frame"):WaitForChild("UIStroke")

-- CONTROLLERS
local CameraController = require(ReplicatedStorage.Controllers.CameraController)
local InteractionController = require(ReplicatedStorage.Controllers.InteractionController)

-- INITIALIZATION


-- CONTROLLER DEF
local CursorController = {
	Name = "CursorController",
	Config = {
		NormalTransp = 0.6,
		HoverTransp = 0.3,
		NormalThickness = 1,
		HoverThickness = 2,
		TranspSpeed = 0.75,
		ThicknessSpeed = 2
	}
}

-- TYPE DEF
export type Controller = typeof(CursorController)

function CursorController.KnitStart(self: Controller)
	RunService.RenderStepped:Connect(function(dt: number)
		local targetTransp
		local targetThickness
		if not CameraController.CurrentCamera or CameraController.CurrentCamera.HideCursor then
			targetTransp = 1
			targetThickness = 0
		elseif InteractionController.HoverInteractables then
			targetTransp = self.Config.HoverTransp
			targetThickness = self.Config.HoverThickness
		else
			targetTransp = self.Config.NormalTransp
			targetThickness = self.Config.NormalThickness
		end
		
		if targetTransp > stroke.Transparency then
			stroke.Transparency = math.min(targetTransp, stroke.Transparency + dt * self.Config.TranspSpeed)
		else
			stroke.Transparency = math.max(targetTransp, stroke.Transparency - dt * self.Config.TranspSpeed)
		end
		
		if targetThickness > stroke.Thickness then
			stroke.Thickness = math.min(targetThickness, stroke.Thickness + dt * self.Config.ThicknessSpeed)
		else
			stroke.Thickness = math.max(targetThickness, stroke.Thickness - dt * self.Config.ThicknessSpeed)
		end
		
		UserInputService.MouseIconEnabled = UserInputService.MouseBehavior == Enum.MouseBehavior.Default
		gui.Enabled = UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default
	end)
end

return CursorController