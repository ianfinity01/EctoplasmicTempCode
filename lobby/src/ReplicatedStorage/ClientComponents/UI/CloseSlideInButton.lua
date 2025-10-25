--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local SlideIn = require(ReplicatedStorage.ClientComponents.UI.SlideIn)

-- CONTROLLERS
local SurfaceGuiController = require(ReplicatedStorage.Controllers.SurfaceGuiController)

local CloseButton = {}
CloseButton.__index = CloseButton

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(CloseButton, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	group: CanvasGroup,
	conn: RBXScriptConnection
}, CloseButton)) & ParentComponent.Class
export type Component = typeof(CloseButton) & ParentComponent.Component

function CloseButton.new(instance: Instance) : Class
	local self = setmetatable({}, CloseButton) :: Class
	self:_init(instance)

	return self
end

function CloseButton._init(self: Class, instance: Instance)
	local group = instance:FindFirstAncestorWhichIsA("CanvasGroup")
	if not instance:IsA("GuiButton") or not group or not group:HasTag("SlideIn") then
		error("CloseSlideIn components can only be put Buttons that are ancestors to CanvasGroups with SlideIn components!")
	end
	
	self.group = group
	
	ParentComponent._init(self, instance)
	
	self.conn = SurfaceGuiController:ConnectClick(instance, function()
		self:Close()
	end)
end

function CloseButton.Close(self: Class)
	local ClientComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)
	local component = ClientComponentController:GetInstanceComponentByTag(self.group, "SlideIn") :: SlideIn.Class?

	if not component then
		return
	end
	
	component:SetVisible(false)
end

function CloseButton.Destroy(self: Class)
	self.conn:Disconnect()
	ParentComponent.Destroy(self)
end

return CloseButton