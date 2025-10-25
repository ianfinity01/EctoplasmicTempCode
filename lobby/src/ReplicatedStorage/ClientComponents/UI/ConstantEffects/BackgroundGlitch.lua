--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BackgroundGlitch = {}
BackgroundGlitch.__index = BackgroundGlitch

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(BackgroundGlitch, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_frameConn: RBXScriptConnection,
	instance: GuiObject
}, BackgroundGlitch)) & ParentComponent.Class
export type Component = typeof(BackgroundGlitch) & ParentComponent.Component

function BackgroundGlitch.new(instance: Instance) : Class
	local self = setmetatable({}, BackgroundGlitch) :: Class
	self:_init(instance)

	return self
end

function BackgroundGlitch._init(self: Class, instance: Instance)
	if not instance:IsA("GuiObject") then
		error(`{script.Name} components should only be on GuiObjects!`)
	end
	
	ParentComponent._init(self, instance)
	
	self._frameConn = RunService.RenderStepped:Connect(function(dt)
		self:OnFrame(dt)
	end)
end

function BackgroundGlitch.OnFrame(self: Class, dt: number)
	self.instance.Position = UDim2.new(-math.random(),0,-math.random(),0)
end

function BackgroundGlitch.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return BackgroundGlitch :: Component