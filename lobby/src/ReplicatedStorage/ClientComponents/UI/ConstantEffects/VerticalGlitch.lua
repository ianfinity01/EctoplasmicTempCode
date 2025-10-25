--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local VerticalGlitch = {}
VerticalGlitch.__index = VerticalGlitch

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(VerticalGlitch, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_frameConn: RBXScriptConnection,
	instance: GuiObject
}, VerticalGlitch)) & ParentComponent.Class
export type Component = typeof(VerticalGlitch) & ParentComponent.Component

function VerticalGlitch.new(instance: Instance) : Class
	local self = setmetatable({}, VerticalGlitch) :: Class
	self:_init(instance)

	return self
end

function VerticalGlitch._init(self: Class, instance: Instance)
	if not instance:IsA("GuiObject") then
		error(`{script.Name} components should only be on GuiObjects!`)
	end
	
	ParentComponent._init(self, instance)
	
	self._frameConn = RunService.RenderStepped:Connect(function(dt)
		self:OnFrame(dt)
	end)
end

function VerticalGlitch.OnFrame(self: Class, dt: number)
	self.instance.Position = UDim2.new(0,0,(1-self.instance.Size.Y.Scale)+math.random(),0)
end

function VerticalGlitch.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return VerticalGlitch :: Component