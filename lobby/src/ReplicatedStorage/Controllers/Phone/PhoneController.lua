--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Enums = require(ReplicatedStorage.Enums)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONSTANTS
local player = Players.LocalPlayer
local Gui = player.PlayerGui:WaitForChild("Phone")
local mainFrame = Gui:WaitForChild("Main")
local RecentAppTemplate = script.RecentApp
local NotifTemplate = script.Notif

-- CONTROLLERS
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)
local ComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)
local SurfaceGuiController = require(ReplicatedStorage.Controllers.SurfaceGuiController)
local PlayerDataController = require(ReplicatedStorage.Controllers.PlayerDataController)

-- COMPONENTS
local TransitionGradient = require(ReplicatedStorage.ClientComponents.UI.TransitionGradient)

-- INITIALIZATION


-- CONTROLLER DEF
local PhoneController = {
	Name = "PhoneController",
	AppChanged = EventEmitter.new() :: EventEmitter.Class<string?>,
	CurrentApp = nil :: string?,
	Recents = {},
	Notifications = {} :: {Notif},
	NotifFrames = {} :: {[Notif]: NotifFrame},
	FrameConns = {} :: {[NotifFrame]: {RBXScriptConnection|EventEmitter.Connection}},
	_readNotifsClose = false
}

-- TYPE DEF
export type Controller = typeof(PhoneController)
type NotifFrame = typeof(NotifTemplate)
type Notif = {
	Read: boolean,
	Title: string,
	Description: string,
	App: string?,
	Image: string
}

function PhoneController.KnitStart(self: Controller)
	RunService.RenderStepped:Connect(function(dt)
		mainFrame.Clock.Date.Text = `{os.date("%A")}, {os.date("%B")} {os.date("%d")}, {os.date("%Y")}`
		mainFrame.Clock.Time.Text = `{os.date("%I")}:{os.date("%M")} {os.date("%p")}`
	end)
	
	local playerSettings = SettingsController:GetSettings()
	PhoneController.Recents = playerSettings:Get(Enums.SettingsKey.PhoneRecents)
	self:_recentsChanged()
	
	self.Notifications = playerSettings:Get(Enums.SettingsKey.Notifications)
	self:UpdateNotifs()
	
	for _, appBttn in mainFrame.Grid:GetChildren() do
		if not appBttn:IsA("TextButton") then
			continue
		end
		
		SurfaceGuiController:ConnectClick(appBttn, function()
			self:SetCurrentApp(appBttn.Name)
		end)
	end
	
	local lastAdornee = nil
	Gui:GetPropertyChangedSignal("Adornee"):Connect(function()
		if lastAdornee == Gui.Adornee then
			return
		end
		
		lastAdornee = Gui.Adornee
		
		if not Gui.Adornee and self._readNotifsClose then
			self._readNotifsClose = false
			for _, notif in self.Notifications do
				notif.Read = true
			end
			self:UpdateNotifs()
		end
	end)
	
	local pData = PlayerDataController:GetData()
	
	self:UpdateStats(pData:GetCredits(), pData:GetLevel(), pData:GetXP()/pData:GetXPToNextLevel())
	pData.changed:Connect(function()
		self:UpdateStats(pData:GetCredits(), pData:GetLevel(), pData:GetXP()/pData:GetXPToNextLevel())
	end)
end

function PhoneController.UpdateStats(self: Controller, credits: number, level: number, percent: number)
	mainFrame.Level.Text = "Lv. "..level
	mainFrame.Balance.Text = credits.." CR"
	mainFrame.Level.Bar.Progress.Size = UDim2.new(0, 6, 1, 0):Lerp(UDim2.new(1, 0, 1, 0), percent)
end

function PhoneController.SetCurrentApp(self: Controller, app: string?)
	local appScreen = self.CurrentApp and Gui:FindFirstChild(self.CurrentApp) :: CanvasGroup?
	if appScreen then
		local gradient = appScreen:FindFirstChildWhichIsA("UIGradient")
		local transition = gradient and ComponentController:GetInstanceComponentByTag(gradient, "TransitionGradient") :: TransitionGradient.Class?
		if transition then
			transition:Transition(1, 4)
			local conn
			conn = transition.posChanged:Connect(function(pos)
				if pos == 1 then
					conn:Disconnect()
					appScreen.Visible = false
				end
			end)
		else
			appScreen.Visible = false
		end
		appScreen.Interactable = false
		appScreen.Active = false
		appScreen.ZIndex = 2
	end
	
	if not app then
		mainFrame.Interactable = true
		return
	end
	
	mainFrame.Interactable = false
	
	self.CurrentApp = app
	local appScreen = Gui:FindFirstChild(app) :: CanvasGroup?
	if appScreen then
		local gradient = appScreen:FindFirstChildWhichIsA("UIGradient")
		local transition = gradient and ComponentController:GetInstanceComponentByTag(gradient, "TransitionGradient") :: TransitionGradient.Class?
		if transition then
			transition:Set(1)
			transition:Transition(0, 4)
		end
		appScreen.Visible = true
		appScreen.Interactable = true
		appScreen.Active = true
		appScreen.ZIndex = 3
	end
	
	local playerSettings = SettingsController:GetSettings()
	table.insert(self.Recents, 1, app)
	playerSettings:Set(Enums.SettingsKey.PhoneRecents, self.Recents)
	self:_recentsChanged()
	
	if self._readNotifsClose then
		self._readNotifsClose = false
		for _, notif in self.Notifications do
			notif.Read = true
		end
		self:UpdateNotifs()
	end
	
	self.AppChanged:Fire(app)
end

function PhoneController.CloseApp(self: Controller)
	self:SetCurrentApp(nil)
end

function PhoneController._recentsChanged(self: Controller)
	for i = 1, #self.Recents do
		local appName = self.Recents[i]
		local existing = mainFrame.Bottom:FindFirstChild(appName)
		if not existing then
			existing = RecentAppTemplate:Clone()
			existing.Parent = mainFrame.Bottom
			existing.Name = appName
			existing.ImageLabel.Image = mainFrame.Grid[appName].ImageLabel.Image
			existing.Visible = true
			SurfaceGuiController:ConnectClick(existing, function()
				self:SetCurrentApp(appName)
			end)
		end
		existing.LayoutOrder = i
	end
end

function PhoneController.GiveNotification(self: Controller, title: string, description: string, image: string, app: string?)
	local notif = {
		Title = title,
		Description = description,
		Image = image,
		App = app,
		Read = false
	} :: Notif
	
	table.insert(self.Notifications, 1, notif)
	
	self:UpdateNotifs()
end

function PhoneController.RemoveNotif(self: Controller, notif)
	local ind = table.find(self.Notifications, notif)
	if ind then
		table.remove(self.Notifications, ind)
	end
	
	local frame = self.NotifFrames[notif] :: NotifFrame
	if not frame then
		return
	end
	
	self.NotifFrames[notif] = nil
	local conns = self.FrameConns[frame]
	for _, conn in conns do
		(conn :: RBXScriptConnection):Disconnect()
	end
	self.FrameConns[frame] = nil
	
	frame:Destroy()
	
	self:UpdateNotifs()
end

function PhoneController.UpdateNotifs(self: Controller)
	for i, notif in self.Notifications do
		local frame = self.NotifFrames[notif] :: NotifFrame
		if not frame then
			frame = NotifTemplate:Clone() :: NotifFrame
			frame.Visible = true
			frame.Parent = mainFrame.Notifs.Inner.ScrollingFrame
			self.NotifFrames[notif] = frame
			self.FrameConns[frame] = {
				RunService.RenderStepped:Connect(function(dt: number)
					if not frame:GetAttribute("Read") then
						frame.UIStroke.UIGradient.Enabled = true
						frame.UIStroke.UIGradient.Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
							ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1):Lerp(Color3.new(1, 0, 0), (math.sin(tick()) + 1)/2)),
							ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1))
						})
						frame.UIStroke.UIGradient.Rotation += dt * 90
					else
						frame.UIStroke.UIGradient.Enabled = false
					end
				end),
				SurfaceGuiController:ConnectClick(frame, function()
					if notif.App then
						self:SetCurrentApp(notif.App)
						self:RemoveNotif(notif)
					end
				end),
				SurfaceGuiController:ConnectClick(frame.Close, function()
					self:RemoveNotif(notif)
				end),
				SurfaceGuiController:ConnectHover(frame, function()
					self._readNotifsClose = true
				end)
			}
		end
		frame.LayoutOrder = i
		frame.ImageLabel.Image = notif.Image
		frame.Header.Text = notif.Title
		frame.Main.Text = notif.Description
		frame:SetAttribute("Read", notif.Read)
	end
	
	mainFrame.Notifs.Inner.ScrollingFrame.NoNotifs.Visible = #self.Notifications == 0
	
	local playerSettings = SettingsController:GetSettings()
	playerSettings:Set(Enums.SettingsKey.Notifications, self.Notifications)
end

return PhoneController