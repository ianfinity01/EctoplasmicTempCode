--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local UserInputService = game:GetService("UserInputService")

-- CLASSES
local ParentClass = require(ReplicatedStorage.LaptopCode.Classes.Process)
local Application = require(ReplicatedStorage.LaptopCode.Classes.ApplicationBase)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONTROLLERS
local ComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)
local SurfaceGuiController = require(ReplicatedStorage.Controllers.SurfaceGuiController)

-- COMPONENTS
local TransitionGradient = require(ReplicatedStorage.ClientComponents.UI.TransitionGradient)

-- CONSTANTS
local player = Players.LocalPlayer
local playerGui = player.PlayerGui
local Gui = playerGui.Laptop
local CanvasTemplate = script.Window

local Window = {}
Window.__index = Window
Window.Config = {
	DefaultSize = Vector2.new(100, 100),
	DefaultPosition = Vector2.new(100, 100),
	EaseTime = 0.35,
	DefaultMinimizeTarget = UDim2.new(0.5, 0, 1, -10)
}
Window.Windows = {}
Window.WindowsChanged = EventEmitter.new() :: EventEmitter.Class<>

setmetatable(Window, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_size: Vector2,
	_position: Vector2,
	_canvas: Canvas,
	_parent: Class?,
	_minimized: boolean,
	_transitionGrad: TransitionGradient.Class,
	_transitionConn: EventEmitter.Connection,
	_title: string,
	_closeConn: EventEmitter.Connection|RBXScriptConnection,
	_minimizeConn: EventEmitter.Connection|RBXScriptConnection,
	minimizedChanged: EventEmitter.Class<>,
	_dragStart: Vector2?,
	_dragConns: {RBXScriptConnection|EventEmitter.Connection}
}, Window)) & ParentClass.Class
type Canvas = typeof(CanvasTemplate)

function Window.new(application: Application.Class?, size: Vector2?, position: Vector2?, title: string?, minimized: boolean?, backless: boolean?): Class
	local self = setmetatable({}, Window) :: Class
	self:_init(application, size, position, title, minimized, backless)

	return self
end

function Window._init(self: Class, application: Application.Class?, size: Vector2?, position: Vector2?, title: string?, minimized: boolean?, backless: boolean?)
	ParentClass._init(self, application)
	
	self._title = title or "New Window"
	self._size = size or Window.Config.DefaultSize
	self._position = position or Window.Config.DefaultPosition
	self._canvas = CanvasTemplate:Clone()
	if backless then
		self._canvas.BackgroundTransparency = 1
		self._canvas.Background.BackgroundTransparency = 1
		self._canvas.Main.BackgroundTransparency = 1
		self._canvas.WindowName.Visible = false
	end
	self._canvas.Parent = Gui.Main.Windows
	self._transitionGrad = ComponentController:GetInstanceComponentByTag(self._canvas.Transition, "TransitionGradient") :: TransitionGradient.Class
	self._minimized = not not minimized
	self.minimizedChanged = EventEmitter.new()
	
	self._closeConn = SurfaceGuiController:ConnectClick(self._canvas.Close, function()
		self:Kill()
	end)
	
	self._minimizeConn = SurfaceGuiController:ConnectClick(self._canvas.Minimize, function()
		local app = self:GetApplication()
		local icon = app and app:GetTaskbarIcon()
		if app and icon then
			self:Minimize(icon.AbsolutePosition + icon.AbsoluteSize/2)
		else
			self:Minimize()
		end
	end)
	
	self:Update()
	
	if self._minimized then
		self._transitionGrad:Set(1)
		self._canvas.Position = Window.Config.DefaultMinimizeTarget
	else
		self._canvas.GroupTransparency = 1
		self._canvas.AnchorPoint = Vector2.zero
		TweenService:Create(self._canvas, TweenInfo.new(Window.Config.EaseTime, Enum.EasingStyle.Linear), {
			GroupTransparency = 0
		}):Play()
	end
	
	self._transitionConn = self._transitionGrad.posChanged:Connect(function(pos: number)
		self._canvas.UIStroke.Transition2.Transparency = self._canvas.Transition.Transparency
		self:_updateVisible(pos)
	end)
	self:_updateVisible(self._transitionGrad.pos)
	
	self._dragConns = {
		SurfaceGuiController:ConnectButtonDown(self._canvas.Drag, function(x, y)
			Gui.DragMouseMove.Visible = true
			self._dragStart = Vector2.new(x, y)
			
			local ind = table.find(Window.Windows, self)
			if ind then
				table.remove(Window.Windows, ind)
				table.insert(Window.Windows, self)
				for _, window in Window.Windows do
					(window :: Class):UpdateZindex()
				end
			end
		end),
		UserInputService.InputEnded:Connect(function(inputObj, processed)
			if not self._dragStart then
				return
			end
			
			if inputObj.UserInputType == Enum.UserInputType.MouseButton1 then
				self._dragStart = nil
				Gui.DragMouseMove.Visible = false
			end
		end),
		SurfaceGuiController:ConnectMouseMove(Gui.DragMouseMove, function(x, y)
			if not self._dragStart then
				return
			end
			
			local new = Vector2.new(math.clamp(x, 10, Gui.DragMouseMove.AbsoluteSize.X) - 10, math.clamp(y, 10, Gui.DragMouseMove.AbsoluteSize.Y - 90))
			local delta = new - self._dragStart
			self._dragStart = new
			
			self._position += delta
			self._canvas.Position = UDim2.new(0, self._position.X, 0, self._position.Y)
		end)
	}
	
	table.insert(Window.Windows, self)
	self:UpdateZindex()
	Window.WindowsChanged:Fire()
end

function Window.UpdateZindex(self: Class)
	local ind = table.find(Window.Windows, self) or 2
	self._canvas.ZIndex = ind
end

function Window._updateVisible(self: Class, transitionPos: number)
	self._canvas.Visible = transitionPos ~= 1
end

function Window.SetTitle(self: Class, title: string)
	self._title = title
	self:Update()
end

function Window.GetTitle(self: Class): string
	return self._title
end

function Window.GetPosition(self: Class): Vector2
	return self._position
end

function Window.GetSize(self: Class): Vector2
	return self._size
end

function Window.SetPosition(self: Class, position: Vector2)
	self._position = position
	self:Update()
end

function Window.SetSize(self: Class, size: Vector2)
	self._size = size
	self:Update()
end

function Window.Update(self: Class)
	if self._minimized then
		return
	end
	
	self._canvas.Position = UDim2.new(0, self._position.X, 0, self._position.Y)
	self._canvas.Size = UDim2.new(0, self._size.X, 0, self._size.Y)
	self._canvas.WindowName.Text = self._title
end

function Window.AddChildren(self: Class, ...: GuiObject)
	for _, object in {...} do
		object.Parent = self._canvas.Main.Objects
	end
end

function Window.GetChild(self: Class, name: string): GuiObject?
	return self._canvas.Main.Objects:FindFirstChild(name)
end

function Window.GetChildren(self: Class): {GuiObject}
	return self._canvas.Main.Objects:GetChildren()
end

function Window.Minimize(self: Class, target: Vector2?)
	if self._minimized then
		return
	end
	
	self._minimized = true
	TweenService:Create(self._canvas, TweenInfo.new(Window.Config.EaseTime, Enum.EasingStyle.Linear), {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = target and UDim2.new(0, target.X, 0, target.Y) or Window.Config.DefaultMinimizeTarget
	}):Play()
	
	self._transitionGrad:Transition(1, 1/Window.Config.EaseTime)
	self.minimizedChanged:Fire()
end

function Window.Show(self: Class)
	if not self._minimized then
		return
	end
	
	self._minimized = false
	TweenService:Create(self._canvas, TweenInfo.new(Window.Config.EaseTime, Enum.EasingStyle.Linear), {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0, self._position.X, 0, self._position.Y)
	}):Play()

	self._transitionGrad:Transition(0, 1/Window.Config.EaseTime)
	self.minimizedChanged:Fire()
end

function Window.IsMinimized(self: Class): boolean
	return self._minimized
end

function Window.Kill(self: Class)
	ParentClass.Kill(self)
	
	TweenService:Create(self._canvas, TweenInfo.new(Window.Config.EaseTime, Enum.EasingStyle.Linear), {
		GroupTransparency = 1
	}):Play()
	Debris:AddItem(self._canvas, Window.Config.EaseTime)
	
	self.minimizedChanged:Destroy()
	
	local ind = table.find(Window.Windows, self)
	if ind then
		table.remove(Window.Windows, ind)
		Window.WindowsChanged:Fire()
	end
	
	for _, conn in self._dragConns do
		(conn :: RBXScriptConnection):Disconnect()
	end
	table.clear(self._dragConns)
end

function Window.AppHasWindow(app: Application.Class): boolean
	local found = false
	for _, window in Window.Windows do
		if (window :: Class):GetApplication() == app then
			found = true
			break
		end
	end
	return found
end

return Window