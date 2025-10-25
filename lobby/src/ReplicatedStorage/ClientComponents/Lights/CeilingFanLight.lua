--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CeilingFan = {}
CeilingFan.__index = CeilingFan
CeilingFan.Config = {
	Speed = 180,
	Acceleration = 47
}

local ParentComponent = require(ReplicatedStorage.ClientComponents.Lights.LightBase)
setmetatable(CeilingFan, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_frameConn: RBXScriptConnection,
	_currentSpeed: number
}, CeilingFan)) & ParentComponent.Class
export type Component = typeof(CeilingFan) & ParentComponent.Component

function CeilingFan.new(instance: Instance) : Class
	local self = setmetatable({}, CeilingFan) :: Class
	self:_init(instance)

	return self
end

function CeilingFan._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
	
	self._currentSpeed = 0
	self._frameConn = RunService.RenderStepped:Connect(function(delta)
		self._currentSpeed = math.clamp(self._currentSpeed + ((self.instance:GetAttribute("On") and 1 or -1) * self.Config.Acceleration) * delta, 0, self.Config.Speed)
		self:Rotate(self._currentSpeed * delta)
	end)
end

function CeilingFan.Rotate(self: Class, angle: number)
	for _, part in self.instance:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "_spin" then
			part.CFrame *= CFrame.Angles(0, math.rad(angle), 0)
		end
	end
end

function CeilingFan.Update(self: Class)
	if self.instance:GetAttribute("On") == nil then
		return
	end

	local on = self.instance:GetAttribute("On")

	for _, light in self.instance:GetDescendants() do
		if not light:IsA("Light") then
			continue
		end

		light.Enabled = on
	end
	
	
end

function CeilingFan.Destroy(self: Class)
	ParentComponent.Destroy(self)
	
	self._frameConn:Disconnect()
end

return CeilingFan :: Component