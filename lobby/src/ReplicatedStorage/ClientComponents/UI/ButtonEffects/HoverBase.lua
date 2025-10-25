--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CONTROLLERS
local SurfaceGuiController = require(ReplicatedStorage.Controllers.SurfaceGuiController)

local HoverBase = {}
HoverBase.__index = HoverBase

local ParentComponent = require(game.ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(HoverBase, ParentComponent)

-- TYPEDEF
export type Class = typeof(setmetatable({}::{
	hovering: boolean,
	mouseDown: boolean,
	_bttnConns: {RBXScriptConnection},
	instance: GuiButton
}, HoverBase)) & ParentComponent.Class
export type Component = typeof(HoverBase) & ParentComponent.Component

function HoverBase._init(self: Class, instance: Instance)
	if not instance:IsA("GuiButton") then
		error("Attempt to add "..tostring(script.Name).." component to a non GuiButton.")
	end
	ParentComponent._init(self, instance)

	self.hovering = false
	self.mouseDown = false

	self._bttnConns = {
		SurfaceGuiController:ConnectHover(instance, function()
			self.hovering = true
			self:MouseEnter()
		end),
		SurfaceGuiController:ConnectHoverEnd(instance, function()
			self.hovering = false
			self:MouseLeave()
		end),
		SurfaceGuiController:ConnectButtonDown(instance, function()
			self.mouseDown = true
			self:MouseDown()
		end),
		SurfaceGuiController:ConnectButtonUp(instance, function()
			self.mouseDown = false
			self:MouseUp()
		end),
		SurfaceGuiController:ConnectMouseMove(instance, function(x, y)
			self:MouseMoved(x, y)
		end),
		game["Run Service"].RenderStepped:Connect(function(dt)
			self:OnFrame(dt)
		end)
	}
end

function HoverBase.OnFrame(self: Class, dt)

end

function HoverBase.MouseEnter(self: Class)

end

function HoverBase.MouseLeave(self: Class)

end

function HoverBase.MouseDown(self: Class)

end

function HoverBase.MouseUp(self: Class)

end

function HoverBase.MouseMoved(self: Class, X: number, Y: number)
	
end

function HoverBase.Destroy(self: Class)
	for _, conn in self._bttnConns do
		conn:Disconnect()
	end
	table.clear(self._bttnConns)

	ParentComponent.Destroy(self)
end

return HoverBase :: Component