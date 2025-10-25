--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local OFFSET = -25
local ANIMATION_LENGTH = 0.4

local SlideIn = {}
SlideIn.__index = SlideIn

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(SlideIn, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	Visible: boolean,
	BasePosition: UDim2,
	VisibilityConn: RBXScriptConnection,
	instance: CanvasGroup
}, SlideIn)) & ParentComponent.Class
export type Component = typeof(SlideIn) & ParentComponent.Component

function SlideIn.new(instance: Instance) : Class
	local self = setmetatable({}, SlideIn) :: Class
	self:_init(instance)

	return self
end

function SlideIn._init(self: Class, instance: Instance)
	if not instance:IsA("CanvasGroup") then
		error("SlideIn components can only be put on CanvasGroups!")
	end
	
	ParentComponent._init(self, instance)
	self.Visible = instance.Visible
	instance.GroupTransparency = self.Visible and 0 or 1
	self.BasePosition = instance.Position
	self.VisibilityConn = instance:GetPropertyChangedSignal("GroupTransparency"):Connect(function()
		self:_updateRawVisible()
	end)
	self:_updateRawVisible()
end

function SlideIn._updateRawVisible(self: Class)
	self.instance.Visible = self.instance.GroupTransparency < 1
end

function SlideIn._fadeOut(self: Class)
	self.instance.Position = self.BasePosition
	self.instance.GroupTransparency = 0
	TweenService:Create(
		self.instance,
		TweenInfo.new(
			ANIMATION_LENGTH,
			Enum.EasingStyle.Sine,
			Enum.EasingDirection.Out
		),
		{
			Position = self.BasePosition - UDim2.new(0, 0, 0, OFFSET)
		}
	):Play()
	TweenService:Create(
		self.instance,
		TweenInfo.new(
			ANIMATION_LENGTH,
			Enum.EasingStyle.Linear
		),
		{
			GroupTransparency = 1
		}
	):Play()
end

function SlideIn._fadeIn(self: Class)
	self.instance.Position = self.BasePosition - UDim2.new(0, 0, 0, OFFSET)
	self.instance.GroupTransparency = 1
	TweenService:Create(
		self.instance,
		TweenInfo.new(
			ANIMATION_LENGTH,
			Enum.EasingStyle.Sine,
			Enum.EasingDirection.Out
		),
		{
			Position = self.BasePosition
		}
	):Play()
	TweenService:Create(
		self.instance,
		TweenInfo.new(
			ANIMATION_LENGTH,
			Enum.EasingStyle.Linear
		),
		{
			GroupTransparency = 0
		}
	):Play()
end

function SlideIn.SetVisibleInstant(self: Class, visible: boolean)
	if self.Visible == visible then
		return
	end
	
	self.Visible = visible
	if visible then
		self.instance.GroupTransparency = 0
		self.instance.Position = self.BasePosition
	else
		self.instance.GroupTransparency = 1
		self.instance.Position = self.BasePosition - UDim2.new(0, 0, 0, OFFSET)
	end
end

function SlideIn.SetVisible(self: Class, visible: boolean)
	if self.Visible == visible then
		return
	end
	
	self.Visible = visible
	if visible then
		self:_fadeIn()
	else
		self:_fadeOut()
	end
end

function SlideIn.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return SlideIn :: Component