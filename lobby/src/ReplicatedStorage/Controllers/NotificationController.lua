--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CONSTANTS
local player = Players.LocalPlayer
local plrGui = player.PlayerGui
local GUI = plrGui:WaitForChild("NotificationGui")
local LargeFrame = GUI:WaitForChild("Large")
local TeleportGui = plrGui:WaitForChild("TeleportGui")
local RunService = game:GetService("RunService")

-- CONTROLLER DEF
local NotificationController = {
	Name = "NotificationController",
	Teleporting = false
}

-- TYPE DEF
export type Controller = typeof(NotificationController)

function NotificationController.LargeNotification(self: Controller, title: string, description: string)
	LargeFrame.Visible = true
	LargeFrame.Title.Text = title
	LargeFrame.Description.Text = description
end

function NotificationController.OpenTeleportGui(self: Controller, image: string, title: string, subtitle: string?)
	TeleportGui.Main.Image = image
	TeleportGui.Main.Bottom.Title.Text = title
	TeleportGui.Main.Bottom.Subtitle.Text = subtitle or ""
	TeleportGui.Enabled = true
	
	if self.Teleporting then
		return
	end
	
	self.Teleporting = true
	TeleportService:SetTeleportGui(TeleportGui)
	TweenService:Create(TeleportGui.Black, TweenInfo.new(1.25, Enum.EasingStyle.Linear), {BackgroundTransparency = 0}):Play()
	wait(1.5)
	TeleportGui.Main.Visible = true
	TweenService:Create(TeleportGui.Black, TweenInfo.new(2, Enum.EasingStyle.Linear), {BackgroundTransparency = 1}):Play()
end

function NotificationController.KnitStart(self: Controller)
	local NotificationService = Knit.GetService("NotificationService")
	
	NotificationService.LargeNotification:Connect(function(title, description)
		self:LargeNotification(title, description)
	end)
	
	NotificationService:Ready()
	
	LargeFrame.Bottom.Close.Activated:Connect(function()
		LargeFrame.Visible = false
	end)
	LargeFrame.Activated:Connect(function()
		LargeFrame.Visible = false
	end)
	
	NotificationService.TeleportGui:Connect(function(image, title, subtitle)
		self:OpenTeleportGui(image, title, subtitle)
	end)
	
	RunService.RenderStepped:Connect(function(dt)
		TeleportGui.Main.Size = UDim2.fromOffset(TeleportGui.Black.AbsoluteSize.X, TeleportGui.Black.AbsoluteSize.Y)
	end)
end

return NotificationController