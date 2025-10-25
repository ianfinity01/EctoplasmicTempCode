--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LoadingDot = {}
LoadingDot.__index = LoadingDot
LoadingDot.Config = {
	Speed = 1,
	OffsetScale = 0.5
}

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(LoadingDot, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	instance: GuiObject,
	t: number,
	_frameConn: RBXScriptConnection,
	y: number,
	offset: number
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
		error("LoadingDot must only be put on GuiObjects!")
	end
	
	self.t = 0
	self.y = 0
	
	local nameNum = tonumber(self.instance.Name)
	self.offset = nameNum and nameNum * LoadingDot.Config.OffsetScale or 0
	
	self._frameConn = RunService.RenderStepped:Connect(function(deltaTime)
		self:OnFrame(deltaTime)
	end)
end

function LoadingDot.OnFrame(self: Class, deltaTime: number)
	self.t += deltaTime * LoadingDot.Config.Speed
	
	local oldY = self.y
	self.y = math.sin(self.t + self.offset)
	
	self.instance.Position += UDim2.new(0, 0, self.y - oldY, 0)
end

function LoadingDot.Destroy(self: Class)
	self._frameConn:Disconnect()	
	
	ParentComponent.Destroy(self)
end

return LoadingDot :: Component