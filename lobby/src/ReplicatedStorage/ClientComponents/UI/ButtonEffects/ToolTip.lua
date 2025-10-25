--!strict
local ToolTip = {}
ToolTip.__index = ToolTip

local ParentComponent = require(script.Parent.HoverBase)
setmetatable(ToolTip, ParentComponent)

-- TYPEDEF
export type Class = typeof(setmetatable({}::{
	label: TextLabel,
	_gui: CanvasGroup | ScreenGui | SurfaceGui | BillboardGui
}, ToolTip)) & ParentComponent.Class
export type Component = typeof(ToolTip) & ParentComponent.Component

function ToolTip.new(instance: Instance): Class
	local self = setmetatable({}, ToolTip) :: Class
	self:_init(instance)
	
	return self
end

function ToolTip._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
	
	self.label = script.ToolTipLabel:Clone()
	local gui = instance:FindFirstAncestorWhichIsA("CanvasGroup") or instance:FindFirstAncestorWhichIsA("ScreenGui") or instance:FindFirstAncestorWhichIsA("SurfaceGui") or instance:FindFirstAncestorWhichIsA("BillboardGui")
	
	if not gui then
		error(`{tostring(script.Name)} must be a descendant of a CanvasGroup, ScreenGui, SurfaceGui, or BillboardGui`)
	end
	
	self._gui = gui
	
	local f = gui:FindFirstChild("ToolTips")
	local folder: Folder
	
	if f and f:IsA("Folder") then
		folder = f
	else
		folder = Instance.new("Folder", gui)
		folder.Name = "ToolTips"
	end
	
	self.label.Parent = folder
	self.label.Visible = false
	self.label.ZIndex = 1000
end

function ToolTip.OnFrame(self: Class, dt: number)
	self.label.Visible = self.hovering
end

function ToolTip.MouseMoved(self: Class, X: number, Y: number)
	local offset = UDim2.new(0,0,0,0)
	
	if self._gui:IsA("CanvasGroup") then
		offset = -UDim2.fromOffset(self._gui.AbsolutePosition.X, self._gui.AbsolutePosition.Y)
	end
	
	self.label.Position = UDim2.new(0, X, 0, Y) + offset
	self.label.Text = self.instance:GetAttribute("ToolTip")
end

function ToolTip.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return ToolTip :: Component