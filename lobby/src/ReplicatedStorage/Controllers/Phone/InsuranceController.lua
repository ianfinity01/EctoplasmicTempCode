--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil = require(ReplicatedStorage.Enums.Util)
local InsuranceDat = require(ReplicatedStorage.Data.Insurance)

-- CONSTANTS
local player = Players.LocalPlayer
local gui = player.PlayerGui:WaitForChild("Phone")
local screen = gui:WaitForChild("Insurance")
local mainFrame = screen:WaitForChild("Main")

-- CLASSES
local PlayerData = require(ReplicatedStorage.Classes.Data.PlayerData)

-- CONTROLLERS
local PhoneController = require(ReplicatedStorage.Controllers.Phone.PhoneController)
local SurfaceGuiController = require(ReplicatedStorage.Controllers.SurfaceGuiController)
local ComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)
local PlayerDataController = require(ReplicatedStorage.Controllers.PlayerDataController)
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)

-- COMPONENTS
local SlideInBase = require(ReplicatedStorage.ClientComponents.UI.SlideInBase)
local SlideIn = require(ReplicatedStorage.ClientComponents.UI.SlideIn)

-- INITIALIZATION


-- CONTROLLER DEF
local InsuranceController = {
	Name = "InsuranceController",
	Frames = {} :: {[Enums.InsuranceTier]: InsuranceFrame},
	_timerConn = nil :: RBXScriptConnection?,
	_confirmTier = nil :: Enums.InsuranceTier?
}
type InsuranceFrame = Frame & {
	Shadow: ImageLabel,
	CanvasGroup: CanvasGroup & {
		Price: Frame & {
			Price: TextLabel,
			TextLabel: TextLabel
		},
		Buy: ImageButton & {
			TextLabel: TextLabel,
			Outline: ImageLabel
		},
		Owned: ImageButton & {
			TextLabel: TextLabel,
			Outline: ImageLabel
		},
		Icon: ImageLabel & {
			Bottom: Frame & {
				Coverage: TextLabel
			}
		},
		Title: TextLabel,
		Outline: ImageLabel,
		BG: ImageLabel
	}
}

-- TYPE DEF
export type Controller = typeof(InsuranceController) & {
	_pDat: PlayerData.Class
}

function InsuranceController.KnitStart(self: Controller)
	self._pDat = PlayerDataController:GetData()
	
	local plrSettings = SettingsController:GetSettings()
	
	SurfaceGuiController:ConnectClick(mainFrame.Close, function()
		PhoneController:CloseApp()
	end)
	
	PhoneController.AppChanged:Connect(function(app)
		if app == "Insurance" then
			for _, frame in self.Frames do
				local group = frame.CanvasGroup
				local slideIn = ComponentController:GetInstanceComponentByTag(group, "SlideInBase") :: SlideInBase.Class
				slideIn:SetVisibleInstant(false)
			end
			
			for _, frame in self.Frames do
				task.wait(0.2)
				local group = frame.CanvasGroup
				local slideIn = ComponentController:GetInstanceComponentByTag(group, "SlideInBase") :: SlideInBase.Class
				slideIn:SetVisible(true)
			end
		end
	end)
	
	for name, enum in Enums.InsuranceTier :: {[string]: Enums.InsuranceTier} do
		local dat = InsuranceDat[enum]
		
		if not dat then
			continue
		end
		
		local frame = mainFrame.Tiers.Scroll[name] :: InsuranceFrame
		self.Frames[enum] = frame
		frame.CanvasGroup.Title.Text = name
		frame.CanvasGroup.Icon.Bottom.Coverage.Text = `{dat.Coverage * 100}% Coverage`
		if dat.Price then
			frame.CanvasGroup.Price.Price.Text = `{dat.Price} CR`
		end
		
		SurfaceGuiController:ConnectClick(frame.CanvasGroup.Buy, function()
			self:_purchaseTier(enum)
		end)
		
		self:_updateTier(enum)
	end
	
	self._pDat.insuranceChanged:Connect(function()
		for tier, _ in self.Frames do
			self:_updateTier(tier)
		end
		plrSettings:Set(Enums.SettingsKey.LastInsurance, self._pDat:GetActiveInsurance())
	end)
	self._pDat.insuranceExpired:Connect(function()
		self:InsuranceExpiredNotif()
	end)
	
	local lastInsurance = plrSettings:Get(Enums.SettingsKey.LastInsurance)
	local newInsurance = plrSettings:Get(Enums.SettingsKey.LastInsurance)
	if lastInsurance ~= newInsurance then
		plrSettings:Set(Enums.SettingsKey.LastInsurance, newInsurance)
		if lastInsurance and not newInsurance then
			self:InsuranceExpiredNotif()
		end
	end
	
	self:UpdateStats()
	self._pDat.changed:Connect(function()
		self:UpdateStats()
	end)
	
	SurfaceGuiController:ConnectClick(screen.Confirmation.Buttons.Cancel, function()
		local slideIn = ComponentController:GetInstanceComponentByTag(screen.Confirmation, "SlideIn") :: SlideIn.Class
		slideIn:SetVisible(false)
	end)
	SurfaceGuiController:ConnectClick(screen.Confirmation.Buttons.Purchase, function()
		local slideIn = ComponentController:GetInstanceComponentByTag(screen.Confirmation, "SlideIn") :: SlideIn.Class
		slideIn:SetVisible(false)
		local tier = self._confirmTier
		if not tier then
			return
		end
		
		slideIn = ComponentController:GetInstanceComponentByTag(screen.Popup, "SlideIn") :: SlideIn.Class
		slideIn:SetVisible(true)
		screen.Popup.Buttons.Visible = false
		screen.Popup.Title.Text = "Purchasing..."
		
		local InsuranceService = Knit.GetService("InsuranceService")
		local s, e = InsuranceService:BuyInsurance(tier):expect()
		if not s then
			screen.Popup.Buttons.Visible = true
			screen.Popup.Title.Text = "ERROR: "..e
		else
			slideIn:SetVisible(false)
		end
	end)
	SurfaceGuiController:ConnectClick(screen.Popup.Buttons.OK, function()
		local slideIn = ComponentController:GetInstanceComponentByTag(screen.Popup, "SlideIn") :: SlideIn.Class
		slideIn:SetVisible(false)
	end)
end

function InsuranceController.UpdateStats(self: Controller)
	screen.Balance.Text = self._pDat:GetCredits().." CR"
	screen.Level.Text = "Lv. "..self._pDat:GetLevel()
end

function InsuranceController.InsuranceExpiredNotif(self: Controller)
	PhoneController:GiveNotification(
		"Insurance Expired",
		"Please go buy a new insurance tier or renew your old tier. You currently have no insurance coverage.",
		gui.Main.Grid.Insurance.ImageLabel.Image,
		"Insurance"
	)
end

function InsuranceController._updateTier(self: Controller, tier: Enums.InsuranceTier)
	local frame = self.Frames[tier]
	if not frame then
		return
	end
	
	local buyBttn = frame.CanvasGroup.Buy
	local ownedBttn = frame.CanvasGroup.Owned
	
	local active = self._pDat:GetActiveInsurance()
	local expiration = self._pDat._insuranceExpiration
	if active == tier then
		buyBttn.Visible = false
		ownedBttn.Visible = true
		
		if self._timerConn then
			self._timerConn:Disconnect()
			self._timerConn = nil
		end
		
		if tier == Enums.InsuranceTier.Supporter then
			ownedBttn.TextLabel.Text = "ACTIVE"
		else
			self._timerConn = RunService.RenderStepped:Connect(function(dt)
				local remaining = math.max(0, expiration - os.time())
				local hrs = math.floor(remaining / 60*60)
				remaining -= hrs * 60 * 60
				local mins = math.floor(remaining / 60)
				remaining -= mins * 60
				remaining = math.floor(remaining)
				ownedBttn.TextLabel.Text = string.format("%02d:%02d:%02d", hrs, mins, remaining)
			end)
		end
	else
		buyBttn.Visible = true
		ownedBttn.Visible = false
		if active and active > tier then
			buyBttn.ImageTransparency = 0.5
			buyBttn.Interactable = false
		else
			buyBttn.ImageTransparency = 0
			buyBttn.Interactable = true
		end
	end
end

function InsuranceController._purchaseTier(self: Controller, tier: Enums.InsuranceTier)
	if not InsuranceDat[tier].Price then
		if tier == Enums.InsuranceTier.Supporter then
			MarketplaceService:PromptPremiumPurchase(player)
		end
		
		return
	end
	self._confirmTier = tier
	local confirm = screen.Confirmation
	local slideIn = ComponentController:GetInstanceComponentByTag(confirm, "SlideIn")  :: SlideIn.Class
	slideIn:SetVisible(true)
	confirm.Title.Text = `Purchase {EnumUtil.GetItemName(Enums.InsuranceTier, tier)} for {InsuranceDat[tier].Price} CR?`
end

return InsuranceController