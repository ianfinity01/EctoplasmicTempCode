--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CONTROLLERS
local InteractionController = require(ReplicatedStorage.Controllers.InteractionController)
local InteractionTextController = require(ReplicatedStorage.Controllers.InteractionTextController)
local ComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)
local LaptopController = require(ReplicatedStorage.Controllers.LaptopController)
local KeyBindController = require(ReplicatedStorage.Controllers.KeyBindController)

-- COMPONENTS
local TransitionGradient = require(ReplicatedStorage.ClientComponents.UI.TransitionGradient)

-- CONSTANTS
local player = Players.LocalPlayer
local PlayerGui = player.PlayerGui
local gui = PlayerGui.Laptop
local guiGrad = gui.Main.UIGradient
local transitionGradient = ComponentController:GetInstanceComponentByTag(guiGrad, "TransitionGradient") :: TransitionGradient.Class

local LaptopOffice = {}
LaptopOffice.__index = LaptopOffice
LaptopOffice.Tag = "LaptopOffice"
LaptopOffice.Config = {
	HoverTransparency = 0,
	RegularTransparency = 0.75
}

local ParentComponent = require(ReplicatedStorage.ClientComponents.Interactable.Camera.OfficeChairInteract)
setmetatable(LaptopOffice, ParentComponent)

gui.AlwaysOnTop = false
transitionGradient:Set(1)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	instance: BasePart & {
		CamCF: Attachment	
	},
	laptop: Laptop,
	_interactText: InteractionTextController.Text?
}, LaptopOffice)) & ParentComponent.Class
export type Component = typeof(LaptopOffice) & ParentComponent.Component
type Laptop = Model & {
	Highlight: Highlight,
	Base: MeshPart,
	ScreenPart: MeshPart,
	Interact: BasePart,
	Screen: BasePart & {
		Attachment0: Attachment,
		Attachment1: Attachment,
		DiscordLightTheme: Beam
	}
}

function LaptopOffice.new(instance: Instance) : Class
	local self = setmetatable({}, LaptopOffice) :: Class
	self:_init(instance)

	return self
end

function LaptopOffice._init(self: Class, instance: Instance)
	self.laptop = instance.Parent :: Laptop
	ParentComponent._init(self, instance)
end

function LaptopOffice.Destroy(self: Class)
	if self._interactText then
		self._interactText:Remove()
		self._interactText = nil
	end
	
	ParentComponent.Destroy(self)
end

function LaptopOffice.OnHover(self: Class)
	ParentComponent.OnHover(self)
	
	self.laptop.Highlight.OutlineTransparency = LaptopOffice.Config.HoverTransparency
	if not self._interactText then
		local key = KeyBindController:GetKeybind(Enums.KeyBind.Interact)
		self._interactText = InteractionTextController:AddInteraction(key, "Use Laptop", Enums.InteractionTextPriority.Interaction)
	end
end

function LaptopOffice.Unhover(self: Class)
	ParentComponent.Unhover(self)
	
	self.laptop.Highlight.OutlineTransparency = LaptopOffice.Config.RegularTransparency
	if self._interactText then
		self._interactText:Remove()
		self._interactText = nil
	end
end

function LaptopOffice.OnEnable(self: Class)
	self.laptop.Highlight.Enabled = true
	ParentComponent.OnEnable(self)
end

function LaptopOffice.OnDisable(self: Class)	
	self.laptop.Highlight.Enabled = false
	ParentComponent.OnDisable(self)
end

function LaptopOffice.DisabledInteract(self: Class)
	if not self._cam then
		return
	end
	
	local success = self._cam:SetScreen({
		Exit = function()
			gui.AlwaysOnTop = false
		
			transitionGradient:Transition(1, 6)
			LaptopController:OnClose()
		end,
		GetCFrame = function()
			return self.instance.CamCF.WorldCFrame
		end
	})
	
	if success then
		gui.AlwaysOnTop = true
		
		transitionGradient:Transition(0, 6)
		LaptopController:OnOpen()
	end
end

return LaptopOffice :: Component