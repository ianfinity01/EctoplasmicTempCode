--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LoadingDot = {}
LoadingDot.__index = LoadingDot
LoadingDot.Config = {
	Length = 1,
}

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(LoadingDot, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	instance: GuiObject,
	_frameConn: RBXScriptConnection
}, LoadingDot)) & ParentComponent.Class
export type Component = typeof(LoadingDot) & ParentComponent.Component

function LoadingDot.new(instance: Instance) : Class
	local self = setmetatable({}, LoadingDot) :: Class
	self:_init(instance)

	return self
end

function LoadingDot._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
	
	if not self.instance:IsA("GuiObject") then
		error(script.Name.." must only be put on GuiObjects!")
	end
	
	self._frameConn = RunService.RenderStepped:Connect(function(deltaTime)
		self:OnFrame(deltaTime)
	end)
end

function LoadingDot.OnFrame(self: Class, deltaTime: number)
	self.instance.Visible = (tick() % LoadingDot.Config.Length) < LoadingDot.Config.Length/2
end

function LoadingDot.Destroy(self: Class)
	self._frameConn:Disconnect()	
	
	ParentComponent.Destroy(self)
end

return LoadingDot :: Component