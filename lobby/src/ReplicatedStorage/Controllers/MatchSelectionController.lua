--!strict
-- SERVICES
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local DifficultyDat = require(ReplicatedStorage.Data.Difficulties)
local RewardDat = require(ReplicatedStorage.Data.RewardMultipliers)
local Enums = require(ReplicatedStorage.Enums)
local Util = require(ReplicatedStorage.Enums.Util)
local ChallengeDat = require(ReplicatedStorage.Data.Challenges)
local MutatorDat = require(ReplicatedStorage.Data.Mutators)
local MapDat = require(ReplicatedStorage.Data.Maps)

-- CLASSES
local RoundDescription = require(ReplicatedStorage.Classes.Data.RoundDescription)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local PlayerData = require(ReplicatedStorage.Classes.Data.PlayerData)
local Settings = require(ReplicatedStorage.Classes.Data.Settings)
local App = require(ReplicatedStorage.LaptopCode.Applications.MissionRadar)

-- CONTROLLERS
local SurfaceGuiController = require(ReplicatedStorage.Controllers.SurfaceGuiController)

-- COMPONENTS
local SlideInBlock = require(ReplicatedStorage.ClientComponents.UI.SlideIn)

-- CONSTANTS
local player = Players.LocalPlayer
local playerGui = player.PlayerGui
local gui = ReplicatedStorage.LaptopCode.Applications.MissionRadar.UI
local mainFrame = gui.Main
local queueFrame = gui.Queue
local mapFrame = gui.Map
local popupFrame = gui.Popup
local challengeFrame = gui.Challenge
local glitchFrame = mainFrame.Map.GlitchFrame
local top = mainFrame.Top
local daily = top.Daily
local weekly = top.Weekly
local rerollText = top.Reroll
local queues = top.Queues
local maps = mainFrame.Maps
local difficultySlider = mapFrame.Frame.DifficultySlider
local MINUTE_LENGTH = 60
local HOUR_LENGTH = 60 * MINUTE_LENGTH
local DAY_LENGTH = 24 * HOUR_LENGTH

-- CONTROLLER DEF
local MatchSelectionController = {
	Name = "MatchSelectionController",
	Config = {
		MapGlitchEffect = {
			MinWait = 0,
			MaxWait = 12,
			Strength = 0.025,
			SlowLength = 2.5,
			FastMinAmount = 1,
			FastMaxAmount = 3,
			FastSingleLength = 0.1,
			Height = 0.14
		},
		DifficultySliderSensitivity = 20 -- in pixels
	},
	ChallengeFrames = {},
	QueueFrames = {},
	MapMutators = {},
	DifficultySliderPosition = Enums.Difficulty.Rookie :: Enums.Difficulty,
	ChallengeSelected = nil :: RoundDescription.Class?,
	QueueSelected = nil :: RoundDescription.Class?,
	MapSelected = nil :: RoundDescription.Class?,
	PlayerData = nil :: PlayerData.Class?,
	Settings = nil :: Settings.Class?,
	QueueType = nil :: Enums.QueueType?,
	QueueIndex = nil :: number?
}

-- TYPEDEF
export type Controller = typeof(MatchSelectionController) & {
	_mapSelectionService: {[any]: any}
}
type Screen = CanvasGroup & {
	Frame: Frame & {
		Multiplier: Frame & {
			Title: TextLabel,
			Total: TextLabel,
			Modifs: Frame & {
				Difficulty: Frame & {
					NameLabel: TextLabel,
					Value: TextLabel
				},
				MapSize: Frame & {
					NameLabel: TextLabel,
					Value: TextLabel
				},
				MutatorModifs: Frame
			}
		},
		Title: TextLabel,
		Image: ImageLabel & {
			MapSize: Frame & {
				Title: TextLabel,
				Value: TextLabel
			}
		},
		MutatorDescriptions: Frame,
		MapName: TextLabel,
		Difficulty: TextLabel
	}
}
type ModifFrame = Frame & {
	Icon: Frame,
	Image: ImageLabel
}
type ChallengeFrame = ImageLabel & {
	Insured: Frame & {
		Title: TextLabel,
		Value: TextLabel
	},
	Modif1: ModifFrame,
	Modif2: ModifFrame,
	Modif3: ModifFrame,
	CanvasGroup: CanvasGroup & {
		Button: TextButton,
		Complete: ImageLabel & {
			Timer: TextLabel,
			Title: TextLabel
		},
		Image: ImageLabel,
		Bonus: TextLabel & {
			Strikethrough: Frame
		},
		Mapname: TextLabel,
		Title: TextLabel
	}
}
type QueueFrame = Frame & {
	Bottom: Frame & {
		Mutator: ImageButton & {
			TextLabel: TextLabel
		},
		Difficulty: TextLabel
	},
	Button: TextButton,
	Image: ImageLabel,
	Mapname: TextLabel
}

do -- util
	function MatchSelectionController.GetGradientForMutator(self: Controller, mutator: string)
		if MutatorDat[mutator].Type == Enums.MutatorType.Positive then
			return script.PositiveGradient:Clone()
		else
			return script.NegativeGradient:Clone()
		end
	end
	
	function MatchSelectionController.TwoDigitString(self: Controller, number: number): string
		local str = tostring(number)
		if string.len(str) == 1 then
			return `0{str}`
		else
			return str
		end
	end

	function MatchSelectionController.FormatTime(self: Controller, duration: number, showSeconds: boolean): string
		local days = math.floor(duration/DAY_LENGTH)
		duration -= days * DAY_LENGTH
		local hours = math.floor(duration/HOUR_LENGTH)
		duration -= hours * HOUR_LENGTH
		local minutes = math.floor(duration/MINUTE_LENGTH)
		duration -= minutes * MINUTE_LENGTH
		local seconds = math.floor(duration)

		local daysStr = self:TwoDigitString(days)
		local hoursStr = self:TwoDigitString(hours)
		local minutesStr = self:TwoDigitString(minutes)
		local secondsStr = self:TwoDigitString(seconds)

		if showSeconds then
			return `{hoursStr}:{minutesStr}:{secondsStr}`
		else
			return `{daysStr}:{hoursStr}:{minutesStr}`
		end
	end
	
	function MatchSelectionController.SetVisibleCanvasGroup(self: Controller, group: CanvasGroup, visible: boolean)
		local ClientComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)
		local component = ClientComponentController:GetInstanceComponentByTag(group, "SlideIn") :: SlideInBlock.Class?
		if not component then
			group.Visible = visible
		else
			component:SetVisible(visible)
		end
	end
end

do -- loading
	function MatchSelectionController.LoadDifficulties(self: Controller)
		for difficultyEnum, dat in DifficultyDat do
			local difficulty = Util.GetItemName(Enums.Difficulty, difficultyEnum)
			local frame = gui.Difficulties.Frame.Frame[difficulty]
			local creakyDat = dat.CreakyFloorboards
			frame.CreakyFloor.Text = `{creakyDat[1]}/{creakyDat[2]}/{creakyDat[3]}`
			frame.Electronics.Text = dat.ElectronicDetection and "Yes" or "No"
			frame.Health.Text = dat.MaxHealth
			frame.HidingSpots.Text = Util.GetItemName(Enums.HidingSpots, dat.HidingSpots)
			frame.InteractionRate.Text = Util.GetItemName(Enums.InteractRate, dat.InteractRate)
			frame.Lure.Text = `{dat.Lure * 100}%`
			frame.RewardMultiplier.Text = `x{RewardDat.Difficulty[difficultyEnum]}`
			frame.Evidence.Text = (dat.Evidence.Temperature and "Temp + " or "")..dat.Evidence.Other
			frame.TempGaps.Text = Util.GetItemName(Enums.TempGaps, dat.TempGaps)
		end
	end

	function MatchSelectionController.LoadChallengeBonuses(self: Controller)
		daily.CanvasGroup.Bonus.Text = `{ChallengeDat.DailyRewards.Credits} CR, {ChallengeDat.DailyRewards.EXP} EXP`
		weekly.CanvasGroup.Bonus.Text = `{ChallengeDat.WeeklyRewards.Credits} CR, {ChallengeDat.WeeklyRewards.EXP} EXP`
	end
end

do -- visuals
	function MatchSelectionController._slowMapGlitch(self: Controller)
		local horizontalOffset = self.Config.MapGlitchEffect.Strength * (-1^(math.random(1,2)))
		
		glitchFrame.Visible = true	
		glitchFrame.Position = UDim2.new(0,0,0,0)
		glitchFrame.AnchorPoint = Vector2.new(0, 1)
		glitchFrame.Image.Position = UDim2.new(horizontalOffset, 0, 1, 0)
		glitchFrame.Image.AnchorPoint = Vector2.new(0, 0)	

		local length = self.Config.MapGlitchEffect.SlowLength
		TweenService:Create(
			glitchFrame,
			TweenInfo.new(
				length,
				Enum.EasingStyle.Linear
			), {
				Position = UDim2.new(0, 0, 1, 0),
				AnchorPoint = Vector2.new(0, 0)
			}
		):Play()
		TweenService:Create(
			glitchFrame.Image,
			TweenInfo.new(
				length,
				Enum.EasingStyle.Linear
			), {
				Position = UDim2.new(horizontalOffset, 0, 0, 0),
				AnchorPoint = Vector2.new(0, 1)
			}
		):Play()
		task.wait(length)
		glitchFrame.Visible = false
	end

	function MatchSelectionController._fastMapGlitch(self: Controller)
		glitchFrame.Visible = true
		for _ = 1, math.random(self.Config.MapGlitchEffect.FastMinAmount, self.Config.MapGlitchEffect.FastMaxAmount) do
			local verticalPos = math.random(0, 100)/100
			local horizontalOffset = self.Config.MapGlitchEffect.Strength * (-1^(math.random(1,2)))
			
			glitchFrame.Position = UDim2.new(0,0,0,0):Lerp(UDim2.new(0,0,1,0), verticalPos)
			glitchFrame.AnchorPoint = Vector2.new(0,1):Lerp(Vector2.new(0,0),verticalPos)
			glitchFrame.Image.Position = UDim2.new(horizontalOffset,0,1,0):Lerp(UDim2.new(horizontalOffset, 0, 0, 0), verticalPos)
			glitchFrame.Image.AnchorPoint = Vector2.new(0,0):Lerp(Vector2.new(1,0),verticalPos)
			
			task.wait(self.Config.MapGlitchEffect.FastSingleLength)
		end
		glitchFrame.Visible = false
	end

	function MatchSelectionController._handleMapGlitchEffect(self: Controller)
		glitchFrame.Visible = false
		glitchFrame.Size = UDim2.new(1, 0, self.Config.MapGlitchEffect.Height, 0)
		glitchFrame.Image.Size = UDim2.new(1, 0, 1/self.Config.MapGlitchEffect.Height, 0)
		task.spawn(function()
			while true do
				task.wait(
					math.random(
						self.Config.MapGlitchEffect.MinWait*10,
						self.Config.MapGlitchEffect.MaxWait*10
					)/10
				)

				if math.random(1, 2) == 1 then
					self:_slowMapGlitch()
				else
					self:_fastMapGlitch()
				end
			end
		end)
	end
end

do -- updating
	function MatchSelectionController.ChallengePlayerDataUpdate(self: Controller, frame: ChallengeFrame, completed: boolean, attempts: number, maxAttempts: number)
		frame.Insured.Value.Text = tostring(math.max(0,
			maxAttempts - attempts
			))
		frame.Insured.Value.TextColor3 = frame.Insured.Value.Text == "0" and Color3.new(1, 0.694118, 0.262745) or Color3.new(1,1,1)
		frame.CanvasGroup.Complete.Visible = completed
		frame.CanvasGroup.Bonus.Strikethrough.Visible = completed
	end
	
	function MatchSelectionController.OnPlayerDataChanged(self: Controller)
		local dailySeed = self._mapSelectionService.DailySeed:Get()
		local weeklySeed = self._mapSelectionService.WeeklySeed:Get()
		
		if not dailySeed or not weeklySeed or not self.PlayerData then
			return
		end
		
		self:ChallengePlayerDataUpdate(
			daily,
			self.PlayerData:GetDailyCompleted(dailySeed),
			self.PlayerData:GetDailyUsedAttempts(dailySeed),
			ChallengeDat.DailyAttempts
		)
				
		self:ChallengePlayerDataUpdate(
			weekly,
			self.PlayerData:GetWeeklyCompleted(weeklySeed),
			self.PlayerData:GetWeeklyUsedAttempts(weeklySeed),
			ChallengeDat.WeeklyAttempts
		)
	end

	function MatchSelectionController.MapMutatorsChanged(self: Controller)
		self:SetVisibleCanvasGroup(mapFrame, false)
		
		local mutators = self._mapSelectionService.Current:Get().MapMutators
		for _, dot in maps:GetChildren() do
			if not dot:IsA("Frame") then
				continue
			end
			
			local mutator = mutators[dot.Name]
			
			if mutator then
				dot.Frame.Modif.Visible = true
				dot.Frame.Modif.Image.Image = MutatorDat[mutator].Icon
				
				local gradient = self:GetGradientForMutator(mutator)
				gradient.Parent = dot.Frame.Modif.Icon
			else
				dot.Frame.Modif.Visible = false
			end
		end
		
		self.MapMutators = mutators
	end

	function MatchSelectionController.CreateQueueFrame(self: Controller, description: RoundDescription.Class, ind: number)
		local frame: QueueFrame = script.QueueTemplate:Clone()
		frame.Parent = queues
		frame.Name = tostring(ind)
		self.QueueFrames[frame] = description

		frame.Image.Image = description:GetMapData().Image
		frame.Mapname.Text = description.map
		frame.Bottom.Difficulty.Text = Util.GetItemName(Enums.Difficulty, description.difficulty)

		local mutator = description.mutators[1]
		if mutator then
			frame.Bottom.Mutator.Visible = true
			frame.Bottom.Mutator.TextLabel.Text = mutator

			local gradient = self:GetGradientForMutator(mutator)
			gradient.Parent = frame.Bottom.Mutator
		else
			frame.Bottom.Mutator.Visible = false
		end
		
		SurfaceGuiController:ConnectClick(frame.Button, function()
			self:ClickQueue(frame) -- MF we all know you exist, shut up 😠 <- added by ai assistant
		end)
	end

	function MatchSelectionController.QueuesChanged(self: Controller)
		self:SetVisibleCanvasGroup(queueFrame, false)
		
		local queuesDat = self._mapSelectionService.Current:Get().Queues
		for _, queue in queues:GetChildren() do
			if queue:IsA("Frame") then
				queue:Destroy()
			end
		end
		table.clear(self.QueueFrames)
		
		for ind, queueDat in queuesDat do
			local description = RoundDescription.fromSerialized(queueDat)
			
			self:CreateQueueFrame(description, ind)
		end
	end

	function MatchSelectionController.UpdateTimers(self: Controller)
		local remaining = math.max(0, self._mapSelectionService.RerollTime:Get() :: number - workspace:GetServerTimeNow())
		rerollText.Text = self:FormatTime(remaining, true)
		
		remaining = math.max(0, self._mapSelectionService.DailyRerollTime:Get() :: number - workspace:GetServerTimeNow())
		daily.CanvasGroup.Complete.Timer.Text = self:FormatTime(remaining, true)
		
		remaining = math.max(0, self._mapSelectionService.WeeklyRerollTime:Get() :: number - workspace:GetServerTimeNow())
		weekly.CanvasGroup.Complete.Timer.Text = self:FormatTime(remaining, false)
	end
	
	function MatchSelectionController.UpdateChallengeFrame(self: Controller, frame: ChallengeFrame, description: RoundDescription.Class)
		self:SetVisibleCanvasGroup(challengeFrame, false)
		
		self.ChallengeFrames[frame] = description
		
		frame.CanvasGroup.Image.Image = description:GetMapData().Image
		frame.CanvasGroup.Mapname.Text = description.map

		frame.Modif1.Visible = false
		frame.Modif2.Visible = false
		frame.Modif3.Visible = false

		for i, mutator in description.mutators do
			local modifFrame = frame:FindFirstChild(`Modif{i}`) :: ModifFrame
			
			if not modifFrame then
				continue
			end

			modifFrame.Visible = true
			modifFrame.Image.Image = MutatorDat[mutator].Icon

			local grad = self:GetGradientForMutator(mutator)
			grad.Parent = modifFrame.Icon
		end
	end
	
	function MatchSelectionController.ShowMessage(self: Controller, title: string, message: string)
		popupFrame.Frame.Title.Text = title
		popupFrame.Frame.Description.Text = message
		self:SetVisibleCanvasGroup(popupFrame, true)
	end
end

do -- selecting
	function MatchSelectionController.SetDifficultySliderPosition(self: Controller, difficulty: Enums.Difficulty)
		if difficulty == self.DifficultySliderPosition then
			return
		end
		
		if App.Object then
			App.Object:WriteSelectedDifficulty(difficulty)
		end
		
		local difficultyName = Util.GetItemName(Enums.Difficulty, difficulty)
		if not difficultyName then
			return
		end
		
		self.DifficultySliderPosition = difficulty
		difficultySlider.Bar.Dot.Position = difficultySlider.Bar.Markers[difficultyName].Position
		self:DifficultySliderMoved(difficulty)
	end
	
	function MatchSelectionController.DifficultySliderMoved(self: Controller, difficulty: Enums.Difficulty)
		local description = self.MapSelected
		
		if not description then
			return
		end
		
		description.difficulty = difficulty
		self:LoadMultiplierOntoScreen(mapFrame, description)
	end
	
	function MatchSelectionController.OnSettingsChanged(self: Controller)
		if not self.Settings then
			return
		end
		
		
	end
	
	function MatchSelectionController.AppOpened(self: Controller)
		if not App.Object then
			return
		end
		
		self:SetDifficultySliderPosition(App.Object:ReadSelectedDifficulty())
	end
	
	function MatchSelectionController._onDifficultySliderDrag(self: Controller, mousePosition: number)
		local closest, closestDist = nil, self.Config.DifficultySliderSensitivity
		
		for _, marker in difficultySlider.Bar.Markers:GetChildren() do
			local dist = math.abs(mousePosition - marker.AbsolutePosition.X)
			if dist < closestDist then
				closestDist = dist
				closest = marker
			end
		end
		
		if not closest then
			return
		end
		
		local difficulty = Enums.Difficulty[closest.Name]
		
		self:SetDifficultySliderPosition(difficulty)
	end
	
	function MatchSelectionController._handleDifficultySlider(self: Controller)
		local dragging = false
		
		UserInputService.InputEnded:Connect(function(obj)
			if obj.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = false
			end
		end)
		
		SurfaceGuiController:ConnectButtonDown(difficultySlider.Clickable, function(x, y)
			dragging = true
			self:_onDifficultySliderDrag(x)
		end)
		
		SurfaceGuiController:ConnectMouseMove(difficultySlider.Clickable, function(x, y)
			if not dragging then
				return
			end
			
			self:_onDifficultySliderDrag(x)
		end)
	end
	
	function MatchSelectionController.CreateMutatorDescriptionFrame(self: Controller, mutator: string)
		local frame = script.MutatorDescriptionTemplate:Clone()
		frame.Mutator.NameLabel.Text = mutator
		frame.Description.Text = MutatorDat[mutator].Description
		
		local gradient = self:GetGradientForMutator(mutator)
		gradient.Parent = frame.Mutator
		
		return frame
	end
	
	function MatchSelectionController.LoadMultiplierOntoScreen(self: Controller, screen: Screen, description: RoundDescription.Class)
		local frame = screen.Frame
		
		frame.Multiplier.Total.Text = `Total: {description:CalculateMultiplier()}x`

		local multipModifs = frame.Multiplier.Modifs
		multipModifs.Difficulty.Value.Text = `{description:GetDifficultyMultiplier()}x`
		multipModifs.MapSize.Value.Text = `+ {description:GetMapSizeBonus()}x`

		for _, bonusFrame in multipModifs.MutatorModifs:GetChildren() do
			if bonusFrame:IsA("Frame") then
				bonusFrame:Destroy()
			end
		end

		local mutatorBonuses = description:GetMutatorBonuses()

		for _, bonus in mutatorBonuses do
			local frame = script.MutatorMultiplierTemplate:Clone()
			frame.NameLabel.Text = bonus[1]
			frame.Value.Text = `+ {bonus[2]}x`
			frame.Parent = multipModifs.MutatorModifs
		end
	end
	
	function MatchSelectionController.LoadDescriptionOntoScreen(self: Controller, screen: Screen, description: RoundDescription.Class)
		local frame = screen.Frame
		local mapData = description:GetMapData()
		
		frame.Image.Image = mapData.Image
		frame.Image.MapSize.Value.Text = Util.GetItemName(Enums.MapSize, mapData.MapSize)
		
		if frame:FindFirstChild("MapName") then
			frame.MapName.Text = description.map
		else
			frame.Title.Text = description.map
		end
		
		if frame:FindFirstChild("Difficulty") then
			frame.Difficulty.Text = `Difficulty: {Util.GetItemName(Enums.Difficulty, description.difficulty)}`
		end
		
		for _, mutatorFrame in frame.MutatorDescriptions:GetChildren() do
			if mutatorFrame:IsA("Frame") then
				mutatorFrame:Destroy()
			end
		end
		
		for _, mutator in description.mutators do
			local descriptionFrame = self:CreateMutatorDescriptionFrame(mutator)
			descriptionFrame.Parent = frame.MutatorDescriptions
		end
		
		self:LoadMultiplierOntoScreen(screen, description)
	end
	
	function MatchSelectionController.ClickMap(self: Controller, mapDot: Frame)
		local map = mapDot.Name
		local mutator = self.MapMutators[map]
		
		if not self.DifficultySliderPosition then
			return
		end
		
		local description = RoundDescription.new(
			self.DifficultySliderPosition,
			map,
			mutator and {mutator} or {}
		)
		self.MapSelected = description
		
		self:LoadDescriptionOntoScreen(mapFrame, description)
		
		self:SetVisibleCanvasGroup(mapFrame, true)
	end
	
	function MatchSelectionController.ClickQueue(self: Controller, frame: QueueFrame)

		local description = self.QueueFrames[frame]

		if not description then
			return
		end

		self.QueueSelected = description
		self.QueueType = Enums.QueueType.Normal
		self.QueueIndex = tonumber(frame.Name)

		self:LoadDescriptionOntoScreen(queueFrame, description)

		self:SetVisibleCanvasGroup(queueFrame, true)
	end
	
	function MatchSelectionController._handleMapClicks(self: Controller)
		for _, map in maps:GetChildren() do
			if not map:IsA("Frame") then
				continue
			end

			SurfaceGuiController:ConnectClick(map.Frame.Inner.Button, function()
				self:ClickMap(map)
			end)
		end
	end
	
	function MatchSelectionController.ClickChallenge(self: Controller, frame: ChallengeFrame)
		local description = self.ChallengeFrames[frame]

		if not description then
			return
		end
		
		self.ChallengeSelected = description
		self.QueueType = (frame == daily) and Enums.QueueType.Daily or Enums.QueueType.Weekly
		self.QueueIndex = nil

		challengeFrame.Frame.Title.Text = string.upper(`{frame.Name} challenge`)
		self:LoadDescriptionOntoScreen(challengeFrame, description)

		self:SetVisibleCanvasGroup(challengeFrame, true)
	end
	
	function MatchSelectionController._handleChallengeClicks(self: Controller)
		SurfaceGuiController:ConnectClick(daily.CanvasGroup.Button, function()
			self:ClickChallenge(daily)
		end)
		
		SurfaceGuiController:ConnectClick(weekly.CanvasGroup.Button, function()
			self:ClickChallenge(weekly)
		end)
	end
end

function MatchSelectionController.KnitStart(self: Controller)
	self:LoadDifficulties()
	self:LoadChallengeBonuses()
	self:_handleMapGlitchEffect()
	
	local PlayerDataController = require(ReplicatedStorage.Controllers.PlayerDataController)
	local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)
	local MatchmakingService = Knit.GetService("MatchmakingService")
	local MatchService = Knit.GetService("MatchService")
	
	local playerData, playerSettings = PlayerDataController:GetData(), SettingsController:GetSettings()
	
	self.PlayerData = playerData
	self.Settings = playerSettings
	
	self._mapSelectionService = Knit.GetService("MapSelectionService")
	
	self:OnPlayerDataChanged()
	playerData.changed:Connect(function()
		self:OnPlayerDataChanged()
	end)
	
	self:OnSettingsChanged()
	playerSettings.changed:Connect(function()
		self:OnSettingsChanged()
	end)
	
	App.Opened:Connect(function()
		self:AppOpened()
	end)
	
	self._mapSelectionService.Current:Observe(function(data)
		self:MapMutatorsChanged()
		self:QueuesChanged()
	end)
	
	self._mapSelectionService.Daily:Observe(function(data)
		local description = RoundDescription.fromSerialized(data)
		self:UpdateChallengeFrame(daily, description)
	end)
	self._mapSelectionService.DailySeed:Observe(function()
		self:OnPlayerDataChanged()
	end)
	
	self._mapSelectionService.Weekly:Observe(function(data)
		local description = RoundDescription.fromSerialized(data)
		self:UpdateChallengeFrame(weekly, description)
	end)
	self._mapSelectionService.WeeklySeed:Observe(function()
		self:OnPlayerDataChanged()
	end)
	
	SurfaceGuiController:ConnectClick(challengeFrame.Frame.QueueButton, function()
		local queued, message
		local s, e = pcall(function()
			queued, message = MatchmakingService:Queue(self.QueueType):expect()
		end)
		self:ShowMessage((queued and s) and "QUEUED" or "FAILED TO QUEUE", message or e)
	end)
	
	SurfaceGuiController:ConnectClick(queueFrame.Frame.QueueButton, function()
		local queued, message
		local s, e = pcall(function()
			queued, message = MatchmakingService:Queue(self.QueueType, self.QueueIndex):expect()
		end)
		self:ShowMessage((queued and s) and "QUEUED" or "FAILED TO QUEUE", message or e)
	end)
	
	SurfaceGuiController:ConnectClick(challengeFrame.Frame.SelectButton, function()
		local selected, message
		local s, e = pcall(function()
			selected, message = MatchService:SelectMatch(self.QueueType):expect()
		end)
		self:ShowMessage((selected and s) and "MISSION SELECTED" or "FAILED TO SELECT MISSION", message or e)
	end)

	SurfaceGuiController:ConnectClick(queueFrame.Frame.SelectButton, function()
		local selected, message
		local s, e = pcall(function()
			selected, message = MatchService:SelectMatch(self.QueueType, self.QueueIndex):expect()
		end)
		self:ShowMessage((selected and s) and "MISSION SELECTED" or "FAILED TO SELECT MISSION", message or e)
	end)
	
	SurfaceGuiController:ConnectClick(mapFrame.Frame.SelectButton, function()
		if not self.MapSelected then
			return
		end
		
		local selected, message
		local s, e = pcall(function()
			selected, message = MatchService:SelectMatchCustom(self.MapSelected.map, self.MapSelected.difficulty):expect()
		end)
		self:ShowMessage((selected and s) and "MAP SELECTED" or "FAILED TO SELECT MAP", message or e)
	end)
	
	SurfaceGuiController:ConnectClick(popupFrame.Frame.Bottom.Close, function()
		self:SetVisibleCanvasGroup(popupFrame, false)
	end)
	
	self:_handleMapClicks()
	self:_handleChallengeClicks()
	self:_handleDifficultySlider()
	
	task.spawn(function()
		while task.wait(1) do
			self:UpdateTimers()
		end
	end)
end

return MatchSelectionController