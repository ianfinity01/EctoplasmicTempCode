--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local SlideInBlock = require(ReplicatedStorage.ClientComponents.UI.SlideIn)

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CONTROLLERS
local SurfaceGuiController = require(ReplicatedStorage.Controllers.SurfaceGuiController)

local DifficultyButton = {}
DifficultyButton.__index = DifficultyButton

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(DifficultyButton, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	difficulties: CanvasGroup,
	conn: RBXScriptConnection
}, DifficultyButton)) & ParentComponent.Class
export type Component = typeof(DifficultyButton) & ParentComponent.Component

function DifficultyButton.new(instance: Instance) : Class
	local self = setmetatable({}, DifficultyButton) :: Class
	self:_init(instance)

	return self
end

function DifficultyButton._init(self: Class, instance: Instance)
	local ui = instance:FindFirstAncestorWhichIsA("Folder") or instance:FindFirstAncestorWhichIsA("ScreenGui") or instance:FindFirstAncestorWhichIsA("SurfaceGui") or instance:FindFirstAncestorWhichIsA("BillboardGui")
	local difficulties = (ui and ui:FindFirstChild("Difficulties"))
	if not instance:IsA("GuiButton") or not difficulties or not difficulties:IsA("CanvasGroup") or not difficulties:HasTag("SlideIn") then
		print(instance:IsA("GuiButton"), ui, self.difficulties)
		error("DifficultyInfoButton components can only be put Buttons that are ancestors Guis with a Difficulty SlideIn Group!")
	end
	
	self.difficulties = difficulties
	
	ParentComponent._init(self, instance)
	
	self.conn = SurfaceGuiController:ConnectClick(instance, function()
		self:Open()
	end)
end

function DifficultyButton.Open(self: Class)
	local ClientComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)
	local component = ClientComponentController:GetInstanceComponentByTag(self.difficulties, "SlideIn") :: SlideInBlock.Class?
	if not component then
		return
	end
	
	component:SetVisible(true)
end

function DifficultyButton.Destroy(self: Class)
	self.conn:Disconnect()
	ParentComponent.Destroy(self)
end

return DifficultyButton :: Component