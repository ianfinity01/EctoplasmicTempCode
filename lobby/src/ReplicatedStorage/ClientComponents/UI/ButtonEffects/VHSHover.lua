--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local VHSHover = {}
VHSHover.__index = VHSHover
VHSHover.Config = {
	Flicker = 1
}

local ParentComponent = require(ReplicatedStorage.ClientComponents.UI.ButtonEffects.HoverBase)
setmetatable(VHSHover, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_frameConn: RBXScriptConnection,
	_hoverTime: number,
	_hoverObj: TextLabel?,
	instance: TextButton
}, VHSHover)) & ParentComponent.Class
export type Component = typeof(VHSHover) & ParentComponent.Component

function VHSHover.new(instance: Instance) : Class
	local self = setmetatable({}, VHSHover) :: Class
	self:_init(instance)

	return self
end

function VHSHover._init(self: Class, instance: Instance)
	if not instance:IsA("TextButton") then
		error("VHSHover must only be on text buttons!")
	end
	
	ParentComponent._init(self, instance)

	self._hoverTime = 0
	self._frameConn = RunService.RenderStepped:Connect(function(dt)
		self:OnFrame(dt)
	end)
end

function VHSHover.Destroy(self: Class)
	ParentComponent.Destroy(self)
	self._frameConn:Disconnect()
end

function VHSHover.OnFrame(self: Class, dt: number)
	if self.hovering then
		self._hoverTime += dt
		
		local obj = self._hoverObj or script.Cursor:Clone()
		obj.Parent = self.instance
		obj.FontFace = self.instance.FontFace
		obj.TextSize = self.instance.TextSize
		obj.Text = self.instance.Text
		obj.Arrow.FontFace = self.instance.FontFace
		obj.Arrow.TextSize = self.instance.TextSize
		obj.Arrow.TextColor3 = self.instance.TextColor3
		obj.Arrow.TextTransparency = self.instance.TextTransparency
		obj.Arrow.TextStrokeTransparency = self.instance.TextStrokeTransparency
		obj.Arrow.TextStrokeColor3 = self.instance.TextStrokeColor3 
		obj.AnchorPoint = Vector2.new(
			if self.instance.TextXAlignment == Enum.TextXAlignment.Left then 0 elseif self.instance.TextXAlignment == Enum.TextXAlignment.Right then 1 else 0.5,
			if self.instance.TextYAlignment == Enum.TextYAlignment.Top then 0 elseif self.instance.TextYAlignment == Enum.TextYAlignment.Bottom then 1 else 0.5
		)
		obj.Position = UDim2.new(obj.AnchorPoint.X, 0, obj.AnchorPoint.Y, 0)
		obj.Visible = self._hoverTime % VHSHover.Config.Flicker < VHSHover.Config.Flicker/2
		
		self._hoverObj = obj
	else
		self._hoverTime = 0
		
		if self._hoverObj then
			self._hoverObj:Destroy()
			self._hoverObj = nil
		end
	end
end

return VHSHover :: Component