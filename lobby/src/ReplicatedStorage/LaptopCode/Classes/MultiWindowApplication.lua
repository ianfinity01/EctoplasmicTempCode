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
	_windows: {Window.Class},
	_minimizationConn: {[Window.Class]: RBXScriptConnection},
	_closeConn: {[Window.Class]: RBXScriptConnection}
}, WindowApplication)) & ParentClass.Class

function WindowApplication.new(name: string): Class
	error(`Attempt to create object of abstract class {script.Name}.`)
end

function WindowApplication._init(self: Class, name: string)
	self._windows = {}
	self._minimizationConn = {}
	self._closeConn = {}
	ParentClass._init(self, name)
end

function WindowApplication.AddWindow(self: Class, window: Window.Class)
	if table.find(self._windows, window) then
		return
	end
	
	table.insert(self._windows, window)
	
	if window then
		self._minimizationConn[window] = window.minimizedChanged:Connect(function()
			self:UpdateTaskbarIcon()
		end)
		self._closeConn[window] = window.killed:Connect(function()
			self:RemoveWindow(window)
		end)
	end
	
	self:UpdateTaskbarIcon()
end

function WindowApplication.RemoveWindow(self: Class, window: Window.Class)
	local ind = table.find(self._windows, window)
	if not ind then
		return
	end
	
	table.remove(self._windows, ind)
	
	self:UpdateTaskbarIcon()
end

function WindowApplication.GetWindows(self: Class): {Window.Class}
	return table.clone(self._windows)
end

function WindowApplication.UpdateTaskbarIcon(self: Class)
	local icon = self:GetTaskbarIcon()
	if not icon then
		return
	end
	
	local targetWidth = 0
	local anyMaximixed = false
	for _, window in self._windows do
		if not window:IsMinimized() then
			anyMaximixed = true
			break
		end
	end
	if #self._windows == 0 then
		targetWidth = 0
	elseif not anyMaximixed then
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

return WindowApplication