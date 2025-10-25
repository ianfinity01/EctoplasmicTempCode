--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local HTTPService = game:GetService("HttpService")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")

-- MODULES
local FS = require(ReplicatedStorage.LaptopCode.MainCode.FileSystem)
local FSObject = require(ReplicatedStorage.LaptopCode.Classes.FSObject)
local ComputerFile = require(ReplicatedStorage.LaptopCode.Classes.File)
local Main = require(ReplicatedStorage.LaptopCode.MainCode.Main)
local Enums = require(ReplicatedStorage.Enums)
local Knit = require(ReplicatedStorage.Packages.Knit)
local Purchases = require(ReplicatedStorage.Data.Purchases)

-- CLASSES
local ParentClass = require(ReplicatedStorage.LaptopCode.Classes.WindowApplication)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Window = require(ReplicatedStorage.LaptopCode.Classes.Window)
local CommandEnvironment = require(ReplicatedStorage.LaptopCode.Classes.CommandEnvironment)
local SettingsClass = require(ReplicatedStorage.Classes.Data.Settings)

-- CONSTANTS
local player = Players.LocalPlayer
local MainFrame = script.UI.Main
local LaptopUi = player.PlayerGui:WaitForChild("Laptop")
local wallpaperSettings = MainFrame:WaitForChild("Main"):WaitForChild("Wallpaper")

-- CONTROLLERS
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)
local SurfaceGuiController = require(ReplicatedStorage.Controllers.SurfaceGuiController)

local Settings = {}
Settings.__index = Settings
Settings.Object = nil :: Class?
Settings.Name = script.Name
Settings.DisplayName = "Settings"
Settings.Icon = "rbxassetid://18111568836"
Settings.OnTaskBar = true
Settings.PremiumOwned = false
Settings.DefaultWallpaper = "rbxassetid://17309675694"

setmetatable(Settings, ParentClass)

-- TYPE DEF
export type Settings = typeof(Settings) & ParentClass.WindowApplication
export type Class = typeof(setmetatable({}::{
	_settings: SettingsClass.Class
}, Settings)) & ParentClass.Class

function Settings.new(): Class
	local self = setmetatable({}, Settings) :: Class
	self:_init()
	
	return self
end

function Settings._init(self: Class)
	if Settings.Object then
		error(`A {Settings.Name} application already exists!`)
	end
	
	ParentClass._init(self, Settings.Name)
	
	self._settings = SettingsController:GetSettings()
	
	Settings.Object = self
	
	MainFrame.Side.User.NameLabel.Text = player.Name
	task.spawn(function()
		MainFrame.Side.User.ImageLabel.Image = Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
	end)
	
	local PurchaseService = Knit.GetService("PurchaseService")
	PurchaseService[tostring(Purchases.Gamepasses.EctOSPremium.Id)]:Observe(function(owned)
		Settings.PremiumOwned = owned
		
		MainFrame.Main.Premium.Buy.Text = owned and "You own EctOS Premium" or "Buy EctOS Premium"
		wallpaperSettings.Cover.Visible = not owned
		wallpaperSettings.Input.Interactable = owned
		wallpaperSettings.Apply.Active = owned
		wallpaperSettings.ClockCheckbox.Active = owned
		wallpaperSettings.WatermarkCheckbox.Active = owned
	end)
	
	wallpaperSettings.Input:GetPropertyChangedSignal("Text"):Connect(function()
		local text = wallpaperSettings.Input.Text
		local newText = ""
		for i = 1, text:len() do
			local char = text:sub(i, i)
			if char ~= " " then
				newText ..= char
			end
		end
		if text ~= newText then
			wallpaperSettings.Input.Text = newText
			return
		end
		wallpaperSettings.Preview.Image = self:_processImage(text) or Settings.DefaultWallpaper
	end)
	
	SurfaceGuiController:ConnectClick(wallpaperSettings.ClockCheckbox, function()
		if not Settings.PremiumOwned then
			return
		end
		
		local clock = not wallpaperSettings.ClockCheckbox.check.Visible
		wallpaperSettings.ClockCheckbox.check.Visible = clock
		self:SetClock(clock)
	end)
	
	SurfaceGuiController:ConnectClick(wallpaperSettings.WatermarkCheckbox, function()
		if not Settings.PremiumOwned then
			return
		end
		
		local watermark = not wallpaperSettings.WatermarkCheckbox.check.Visible
		wallpaperSettings.WatermarkCheckbox.check.Visible = watermark
		self:SetWatermark(watermark)
	end)
	
	SurfaceGuiController:ConnectClick(wallpaperSettings.Apply, function()
		if not Settings.PremiumOwned then
			return
		end
		
		self:SetWallpaper(self:_processImage(wallpaperSettings.Input.Text))
	end)
	
	SurfaceGuiController:ConnectClick(MainFrame.Main.Premium.Buy, function()
		if Settings.PremiumOwned then
			return
		end
		
		MarketplaceService:PromptGamePassPurchase(player, Purchases.Gamepasses.EctOSPremium.Id)
	end)
	
	local wallpaper = self._settings:Get(Enums.SettingsKey.ComputerWallpaper) :: string?
	wallpaperSettings.Input.Text = wallpaper or ""
	self:SetWallpaper(wallpaper)
	
	local clock = self._settings:Get(Enums.SettingsKey.ComputerClock)
	wallpaperSettings.ClockCheckbox.check.Visible = clock
	self:SetClock(clock)
	
	local watermark = self._settings:Get(Enums.SettingsKey.ComputerWatermark)
	wallpaperSettings.WatermarkCheckbox.check.Visible = watermark
	self:SetWatermark(watermark)
end

function Settings._processImage(self: Class, text: string): string?
	if text == "" then
		return nil
	end
	
	if tonumber(text) then
		return "rbxassetid://"..text
	end
	
	return text
end

function Settings.SetWallpaper(self: Class, wallpaper: string?)
	self._settings:Set(Enums.SettingsKey.ComputerWallpaper, wallpaper)
	LaptopUi.Main.Wallpaper.Image = wallpaper or Settings.DefaultWallpaper
end

function Settings.SetClock(self: Class, clock: boolean)
	self._settings:Set(Enums.SettingsKey.ComputerClock, clock)
	LaptopUi.Main.Wallpaper.Clock.Visible = clock
end

function Settings.SetWatermark(self: Class, watermark: boolean)
	self._settings:Set(Enums.SettingsKey.ComputerWatermark, watermark)
	LaptopUi.Main.Wallpaper.Watermark.Visible = watermark
end

function Settings.Install(): Class
	if Settings.Object then
		error(`Cannot install, a {Settings.Name} application already exists!`)
	end
	
	Main:SaveState()
	
	return Settings.new()
end

function Settings.Uninstall(self: Class)
	error("Cannot uninstall settings!")
end

function Settings.GetIcon(self: Class): string
	return Settings.Icon
end

function Settings.Execute(self: Class, env: CommandEnvironment.Class, ...: string)
	ParentClass.Execute(self, env, ...)
	
	local window = self:OpenWindow()
	env:AddOutput("\n")
	local killConn = env.interrupt:Connect(function()
		window:Kill()
	end)
	window.killed:Wait()
	killConn:Disconnect()
	env:AddOutput("\n")
end

function Settings.OpenWindow(self: Class): Window.Class
	local window = self:GetWindow()
	if window then
		window:Show()
		return window
	end
	
	local window = Window.new(self, Vector2.new(640, 520), Vector2.new(300, 200), Settings.DisplayName, false, true)
	window:AddChildren(unpack(script.UI:GetChildren()))
	self:SetWindow(window)
	window.killed:Once(function()
		for _, child in window:GetChildren() do
			child.Parent = script.UI
			local clone = child:Clone()
			window:AddChildren(clone)
		end
	end)
	return window
end

function Settings.OnTaskbarPress(self: Class)
	local window = self:GetWindow()
	if window then
		if window:IsMinimized() then
			window:Show()
		else
			window:Minimize()
		end
	else
		self:OpenWindow()
	end
end

return Settings