--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local StoreData = require(ReplicatedStorage.Data.Equipment)
local Enums = require(ReplicatedStorage.Enums)
local InsuranceData = require(ReplicatedStorage.Data.Insurance)
local LoadoutSlotData = require(ReplicatedStorage.Data.LoadoutSlots)
local PurchaseData = require(ReplicatedStorage.Data.Purchases)

-- CONSTANTS
local player = Players.LocalPlayer
local gui = player.PlayerGui:WaitForChild("Phone")
local screen = gui:WaitForChild("Equipment")
local mainFrame = screen:WaitForChild("Main")
local tweenInfo = TweenInfo.new(0.5, Enum.EasingStyle.Quint)

-- CLASSES
local PlayerData = require(ReplicatedStorage.Classes.Data.PlayerData)
local Loadout = require(ReplicatedStorage.Classes.Data.EquipmentLoadout)

-- CONTROLLERS
local PhoneController = require(ReplicatedStorage.Controllers.Phone.PhoneController)
local SurfaceGuiController = require(ReplicatedStorage.Controllers.SurfaceGuiController)
local PlayerDataController = require(ReplicatedStorage.Controllers.PlayerDataController)
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)
local ComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)

-- COMPONENT
local SlideIn = require(ReplicatedStorage.ClientComponents.UI.SlideIn)

-- INITIALIZATION


-- CONTROLLER DEF
local EquipmentController = {
	Name = "EquipmentController",
	Frames = {} :: {[string]: EquipmentFrame},
	FrameTiers = {} :: {[EquipmentFrame]: {[string]: TierFrame}},
	TierPrices = {} :: {[TierFrame]: number},
	TierLevels = {} :: {[TierFrame]: number},
	Collapseds = {} :: {[TierFrame]: boolean},
	TierAnimationStates = {} :: {[TierFrame]: boolean},
	FrameAnimationStates = {} :: {[Frame]: boolean},
	ActiveLoadout = Loadout.new(),
	savedLoadouts = {} :: {[string]: Loadout.Serialized},
	PresetFrames = {} :: {[number]: PresetFrame},
	_confirmCallback = nil :: () -> ()?
}

-- TYPE DEF
export type Controller = typeof(EquipmentController)
export type EquipmentFrame = typeof(script.Frame)
export type TierFrame = typeof(script.Tier)
export type PresetFrame = typeof(script.Preset)

function EquipmentController.KnitStart(self: Controller)
	SurfaceGuiController:ConnectClick(mainFrame.Close, function()
		PhoneController:CloseApp()
	end)
	
	local mySettings = SettingsController:GetSettings()
	local loadouts = mySettings:Get(Enums.SettingsKey.SavedLoadouts)
	self.ActiveLoadout:Load(loadouts["0"])
	for i, loadout in loadouts do
		if i == "0" then
			continue
		end
		self.savedLoadouts[i] = loadout
	end
	
	local pData = PlayerDataController:GetData()
	
	self.ActiveLoadout.changed:Connect(function()
		self:Save()
		for _, frame in self.Frames do
			self:UpdateFrame(frame)
		end
		self:UpdatePriceDisplays()
	end)
	self:UpdatePriceDisplays()
	self:UpdateStats()
	
	pData.insuranceChanged:Connect(function()
		self:UpdatePriceDisplays()
		self:UpdateStats()
	end)
	
	for name, data in StoreData :: {[string]: StoreData.Data} do
		local frame = script.Frame:Clone()
		frame.Parent = mainFrame.Equipment.Scroll
		frame.Name = name
		frame.Main.Main.NameLabel.Text = name
		self.Frames[name] = frame
		self.FrameTiers[frame] = {}
		self.FrameAnimationStates[frame] = false
		self.Collapseds[frame] = true
		
		for tier, tierDat in data.Tiers do
			local tierFrame = script.Tier:Clone()
			tierFrame.Parent = frame
			tierFrame.Name = tier
			tierFrame.Main.NameLabel.Text = tier
			tierFrame.Main.Price.Text = `{tierDat.Price} CR`
			tierFrame.Main.Unlock.Text = `LEVEL {tierDat.Level}`
			self.TierAnimationStates[tierFrame] = false
			self.FrameTiers[frame][tier] = tierFrame
			self.TierPrices[tierFrame] = tierDat.Price
			self.TierLevels[tierFrame] = tierDat.Level
			
			SurfaceGuiController:ConnectClick(tierFrame.Main, function()
				if tierDat.Level > pData:GetLevel() then
					return
				end
				
				if self.ActiveLoadout:GetItemTier(name) ~= tier then
					self.ActiveLoadout:AddItem(name, tier)
				else
					self.ActiveLoadout:RemoveItem(name)
				end
			end)
		end
		
		SurfaceGuiController:ConnectClick(frame.Main.Main, function()
			if frame.Main.Main.Unlock.Visible then
				return
			end
			
			self.Collapseds[frame] = not self.Collapseds[frame]
			if self.Collapseds[frame] then
				TweenService:Create(frame, tweenInfo, {Size = UDim2.new(1, 0, 0, 40)}):Play()
			else
				TweenService:Create(frame, tweenInfo, {Size = UDim2.new(1, 0, 0, 40*#frame:GetChildren())}):Play()
			end
		end)
		
		self:UpdateFrame(frame)
	end
	
	self.PresetFrames = {}
	
	for i = 1, LoadoutSlotData.MaxSlots do
		local owned = i <= pData:GetLoadoutSlots()
		local preset = script.Preset:Clone()
		preset.Parent = screen.Presets.ScrollingFrame
		preset.PresetName.Text = `Preset {i}`
		preset.Blocker.Visible = not owned
		preset:SetAttribute("Owned", owned)
		
		
		SurfaceGuiController:ConnectClick(preset.Load, function()
			if not preset:GetAttribute("Owned") then
				return
			end
			
			local component = ComponentController:GetInstanceComponentByTag(screen.Warning, "SlideIn") :: SlideIn.Class
			component:SetVisible(true)
			
			screen.Warning.Title.Text = "Warning: this will overwrite your current loadout"
			screen.Warning.Buttons.Continue.TextLabel.Text = "Load"
			
			self._confirmCallback = function()
				local component = ComponentController:GetInstanceComponentByTag(screen.Presets, "SlideIn") :: SlideIn.Class
				component:SetVisible(false)
				
				local targetLoadout = self.savedLoadouts[tostring(i)]
				self.ActiveLoadout:Load(targetLoadout)
			end
		end)
		
		SurfaceGuiController:ConnectClick(preset.Blocker, function()
			if preset:GetAttribute("Owned") then
				return
			end
			
			if pData:GetLoadoutSlots() >= LoadoutSlotData.MaxSlots then
				return
			end
			
			MarketplaceService:PromptProductPurchase(player, PurchaseData.Products.ExtraLoadoutSlot.Id)
		end)
		
		SurfaceGuiController:ConnectClick(preset.Save, function()
			if not preset:GetAttribute("Owned") then
				return
			end

			local component = ComponentController:GetInstanceComponentByTag(screen.Warning, "SlideIn") :: SlideIn.Class
			component:SetVisible(true)

			screen.Warning.Title.Text = "Warning: this will overwrite this loadout"
			screen.Warning.Buttons.Continue.TextLabel.Text = "Save"

			self._confirmCallback = function()
				local component = ComponentController:GetInstanceComponentByTag(screen.Presets, "SlideIn") :: SlideIn.Class
				component:SetVisible(false)

				self.savedLoadouts[tostring(i)] = self.ActiveLoadout:Serialize()
				self:Save()
			end
		end)
		
		self.PresetFrames[i] = preset
	end
	
	pData.changed:Connect(function()
		for i, preset in self.PresetFrames do
			local owned = i <= pData:GetLoadoutSlots()
			preset.Blocker.Visible = not owned
			preset:SetAttribute("Owned", owned)
		end
	end)
	
	SurfaceGuiController:ConnectClick(mainFrame.Buttons.Save, function()
		local component = ComponentController:GetInstanceComponentByTag(screen.Presets, "SlideIn") :: SlideIn.Class
		component:SetVisible(true)
		
		for _, frame in self.PresetFrames do
			frame.Save.Visible = true
			frame.Load.Visible = false
		end
		
		screen.Presets.Title.Text = "Save Preset"
	end)
	
	SurfaceGuiController:ConnectClick(mainFrame.Buttons.Load, function()
		local component = ComponentController:GetInstanceComponentByTag(screen.Presets, "SlideIn") :: SlideIn.Class
		component:SetVisible(true)

		for _, frame in self.PresetFrames do
			frame.Save.Visible = false
			frame.Load.Visible = true
		end
		screen.Presets.Title.Text = "Load Preset"
	end)
	
	SurfaceGuiController:ConnectClick(screen.Presets.Close, function()
		local component = ComponentController:GetInstanceComponentByTag(screen.Presets, "SlideIn") :: SlideIn.Class
		component:SetVisible(false)
	end)
	
	SurfaceGuiController:ConnectClick(screen.Warning.Buttons.Continue, function()
		local component = ComponentController:GetInstanceComponentByTag(screen.Warning, "SlideIn") :: SlideIn.Class
		component:SetVisible(false)
		
		if self._confirmCallback then
			self._confirmCallback()
			self._confirmCallback = nil
		end
	end)
	
	SurfaceGuiController:ConnectClick(screen.Warning.Buttons.Cancel, function()
		local component = ComponentController:GetInstanceComponentByTag(screen.Warning, "SlideIn") :: SlideIn.Class
		component:SetVisible(false)
		self._confirmCallback = nil
	end)
	
	pData.changed:Connect(function()
		for _, frame in self.Frames do
			self:UpdateFrame(frame)
		end
	end)
end

function EquipmentController.UpdatePriceDisplays(self: Controller)
	local pData = PlayerDataController:GetData()
	
	local price = self.ActiveLoadout:CalculatePrice()
	mainFrame.PriceDisplay.TotalPrice.Text = `{price} CR`
	mainFrame.PriceDisplay.TotalPrice.TextColor3 = price > pData:GetCredits() and Color3.new(1, 0.25, 0.25) or Color3.new(1, 1, 1)
	local insurance = pData:GetActiveInsurance()
	if not insurance then
		mainFrame.PriceDisplay.Refund.Text = "0 CR"
	else
		local coverage = InsuranceData[insurance].Coverage
		mainFrame.PriceDisplay.Refund.Text = `{math.floor(price*coverage)} CR`
	end
end

function EquipmentController.UpdateStats(self: Controller)
	local pData = PlayerDataController:GetData()
	
	screen.Balance.Text = pData:GetCredits().." CR"
	screen.Level.Text = "Lv. "..pData:GetLevel()
end

function EquipmentController.Save(self: Controller)
	local mySettings = SettingsController:GetSettings()
	local loadouts = table.clone(self.savedLoadouts)
	loadouts["0"] = self.ActiveLoadout:Serialize()
	mySettings:Set(Enums.SettingsKey.SavedLoadouts, loadouts)
end

function EquipmentController.UpdateFrame(self: Controller, frame: EquipmentFrame)
	local pData = PlayerDataController:GetData()
	local myLevel = pData:GetLevel()
	
	local minLevel = math.huge
	local tiers = {}
	for tier, tierFrame in self.FrameTiers[frame] do
		local level = self.TierLevels[tierFrame]
		if level < minLevel then
			minLevel = level
		end
		if level > myLevel then
			tierFrame.Main.Unlock.Visible = true
			tierFrame.Main.NameLabel.TextYAlignment = Enum.TextYAlignment.Top
			tierFrame.Main.NameLabel.TextTransparency = 0.5
			tierFrame.Main.Price.Visible = false
		else
			tierFrame.Main.Unlock.Visible = false
			tierFrame.Main.NameLabel.TextYAlignment = Enum.TextYAlignment.Center
			tierFrame.Main.NameLabel.TextTransparency = 0
			tierFrame.Main.Price.Visible = true
		end
		local equipped = self.ActiveLoadout:GetItemTier(frame.Name) == tier
		if equipped ~= self.TierAnimationStates[tierFrame] then
			self.TierAnimationStates[tierFrame] = equipped
			if equipped then
				TweenService:Create(tierFrame.Main, tweenInfo, {Position = UDim2.new(1, 0, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5)}):Play()
				TweenService:Create(tierFrame.Main.UIGradient, tweenInfo, {Offset = Vector2.new(0, 0)}):Play()
			else
				TweenService:Create(tierFrame.Main, tweenInfo, {Position = UDim2.new(0, 0, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5)}):Play()
				TweenService:Create(tierFrame.Main.UIGradient, tweenInfo, {Offset = Vector2.new(0.4, -0.4)}):Play()
			end
		end
		table.insert(tiers, tierFrame)
	end
	
	table.sort(tiers, function(a, b)
		return self.TierPrices[a] < self.TierPrices[b]
	end)
	
	for i, tierFrame in tiers do
		tierFrame.Position = UDim2.new(0, 40, 0, 40*i)
	end
	
	if minLevel > myLevel then
		frame.Size = UDim2.new(1, 0, 0, 40)
		frame.Main.Main.Unlock.Visible = true
		frame.Main.Main.NameLabel.TextYAlignment = Enum.TextYAlignment.Top
		frame.Main.Main.NameLabel.TextTransparency = 0.5
		frame.Main.Main.ActiveLabel.Visible = false
	else
		if self.Collapseds[frame] then
			frame.Size = UDim2.new(1, 0, 0, 40)
		else
			frame.Size = UDim2.new(1, 0, 0, 40*#frame:GetChildren())
		end
		frame.Main.Main.Unlock.Visible = false
		frame.Main.Main.NameLabel.TextYAlignment = Enum.TextYAlignment.Center
		frame.Main.Main.NameLabel.TextTransparency = 0
		frame.Main.Main.ActiveLabel.Visible = true
	end
	
	frame.LayoutOrder = minLevel
	frame.Main.Main.Unlock.Text = `REQUIRES LEVEL {minLevel}`
	frame.Main.Main.ActiveLabel.Text = self.ActiveLoadout:GetItemTier(frame.Name) or ""
	
	local equipped = self.ActiveLoadout:HasItem(frame.Name)
	if equipped ~= self.FrameAnimationStates[frame] then
		self.FrameAnimationStates[frame] = equipped
		if equipped then
			TweenService:Create(frame.Main.Main, tweenInfo, {Position = UDim2.new(1, 0, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5)}):Play()
			TweenService:Create(frame.Main.Main.UIGradient, tweenInfo, {Offset = Vector2.new(0, 0)}):Play()
		else
			TweenService:Create(frame.Main.Main, tweenInfo, {Position = UDim2.new(0, 0, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5)}):Play()
			TweenService:Create(frame.Main.Main.UIGradient, tweenInfo, {Offset = Vector2.new(0.4, -0.4)}):Play()
		end
	end
end

return EquipmentController