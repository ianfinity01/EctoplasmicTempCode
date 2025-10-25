--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil = require(ReplicatedStorage.Enums.Util)
local MapData = require(ReplicatedStorage.Data.Maps)

-- CONSTANTS
local player = Players.LocalPlayer
local plrGui = player.PlayerGui
local gui = plrGui:WaitForChild("Queue")

-- INITIALIZATION
local searchingVisible = false
local foundVisible = false
local searchStart = nil
local elevatorTime = nil

-- CONTROLLER DEF
local QueueController = {
	Name = "QueueController"
}

-- TYPE DEF
export type Controller = typeof(QueueController)

function QueueController.KnitStart(self: Controller)
	local MatchmakingService = Knit.GetService("MatchmakingService")
	MatchmakingService.GroupData:Observe(function(data)
		if not data then
			self:ToggleSearching(false)
			self:ToggleFound(false)
			elevatorTime = nil
			searchStart = nil
			gui.Searching.Cancel.Visible = false
			return
		end
		
		if data.Status == Enums.MatchmakingStatus.Queueing then
			self:ToggleSearching(true)
			self:ToggleFound(false)
			gui.Searching.DifficultyLabel.Text = ""
			gui.Searching.TimeLabel.Text = "0:00"
			searchStart = nil
			elevatorTime = nil
			gui.Searching.Status.Text = "Queueing"
			gui.Searching.PartyLabel.Text = ""
			gui.Searching.Image.ImageTransparency = 1
			gui.Searching.Cancel.Visible = false
		elseif data.Status == Enums.MatchmakingStatus.Searching then
			self:ToggleSearching(true)
			self:ToggleFound(false)
			gui.Searching.DifficultyLabel.Text = EnumUtil.GetItemName(Enums.Difficulty, data.Difficulty)
			searchStart = data.StartTime
			elevatorTime = nil
			gui.Searching.Status.Text = "Searching"
			gui.Searching.PartyLabel.Text = `{data.PartySize} Player Party`
			gui.Searching.Image.Image = MapData[data.Map].Image
			TweenService:Create(gui.Searching.Image, TweenInfo.new(1.5, Enum.EasingStyle.Linear), {
				ImageTransparency = 0
			}):Play()
			gui.Searching.Cancel.Visible = true
		elseif data.Status == Enums.MatchmakingStatus.Complete then
			self:ToggleSearching(false)
			self:ToggleFound(true)
			searchStart = nil
			elevatorTime = data.SendTime
			gui.Searching.Cancel.Visible = false
		end
	end)
	
	RunService.RenderStepped:Connect(function(dt)
		if searchStart then
			local elapsed = game.Workspace:GetServerTimeNow() - searchStart
			local seconds = tostring(math.floor(elapsed % 60))
			local minutes = math.floor(elapsed / 60)
			if seconds:len() == 1 then
				seconds = "0"..seconds
			end
			gui.Searching.TimeLabel.Text = `{minutes}:{seconds}`
		end
		if elevatorTime then
			local remaining = math.max(elevatorTime - game.Workspace:GetServerTimeNow(), 0)
			local seconds = tostring(math.floor(remaining % 60))
			local minutes = math.floor(remaining / 60)
			if seconds:len() == 1 then
				seconds = "0"..seconds
			end
			gui.Found.TimeLabel.Text = `{minutes}:{seconds}`
		end
	end)
end

function QueueController.ToggleSearching(self: Controller, visible: boolean)
	if searchingVisible == visible then
		return
	end
	searchingVisible = visible
	TweenService:Create(gui.Searching, TweenInfo.new(0.5, Enum.EasingStyle.Linear), {
		Position = UDim2.new(0.5, 0, 0, visible and 0 or -50),
		AnchorPoint = Vector2.new(0.5, visible and 0 or 1)
	}):Play()
end

function QueueController.ToggleFound(self: Controller, visible: boolean)
	if foundVisible == visible then
		return
	end
	foundVisible = visible
	TweenService:Create(gui.Found, TweenInfo.new(0.5, Enum.EasingStyle.Linear), {
		Position = UDim2.new(0.5, 0, 0, visible and 0 or -10),
		AnchorPoint = Vector2.new(0.5, visible and 0 or 1)
	}):Play()
end

return QueueController