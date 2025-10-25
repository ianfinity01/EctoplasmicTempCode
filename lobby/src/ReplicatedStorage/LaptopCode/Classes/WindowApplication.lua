--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local TweenService = game:GetService("TweenService")

-- CLASSES
local ParentClass = require(ReplicatedStorage.LaptopCode.Classes.ApplicationBase)
local Window = require(ReplicatedStorage.LaptopCode.Classes.Window)

local WindowApplication = {}
WindowApplication.__index = WindowApplication

setmetatable(WindowApplication, ParentClass)

-- TYPE DEF
export type WindowApplication = typeof(WindowApplication) & ParentClass.Application
export type Class = typeof(setmetatable({}::{
	_window: Window.Class?,
	_minimizationConn: RBXScriptConnection?,
	_closeConn: RBXScriptConnection?
}, WindowApplication)) & ParentClass.Class

function WindowApplication.new(name: string): Class
	error(`Attempt to create object of abstract class {script.Name}.`)
end

function WindowApplication._init(self: Class, name: string)
	ParentClass._init(self, name)
end

function WindowApplication.SetWindow(self: Class, window: Window.Class?)
	if self._window == window then
		return
	end
	
	if self._minimizationConn then
		self._minimizationConn:Disconnect()
		self._minimizationConn = nil
	end
	if self._closeConn then
		self._closeConn:Disconnect()
		self._closeConn = nil
	end
	
	self._window = window
	
	if window then
		self._minimizationConn = window.minimizedChanged:Connect(function()
			self:UpdateTaskbarIcon()
		end)
		self._closeConn = window.killed:Connect(function()
			self:SetWindow(nil)
		end)
	end
	
	self:UpdateTaskbarIcon()
end

function WindowApplication.UpdateTaskbarIcon(self: Class)
	local icon = self:GetTaskbarIcon()
	if not icon then
		return
	end
	
	local targetWidth = 0
	if not self._window then
		targetWidth = 0
	elseif self._window:IsMinimized() then
		targetWidth = 8
	else
		targetWidth = 16
	end
	
	TweenService:Create(icon.Open, TweenInfo.new(0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		Size = UDim2.new(0, targetWidth, 0, 8)
	}):Play()
end

function WindowApplication.SetTaskbarIcon(self: Class, taskbarIcon: ParentClass.TaskbarIcon)
	ParentClass.SetTaskbarIcon(self, taskbarIcon)
	
	self:UpdateTaskbarIcon()
end

function WindowApplication.GetWindow(self: Class): Window.Class?
	return self._window
end

return WindowApplication