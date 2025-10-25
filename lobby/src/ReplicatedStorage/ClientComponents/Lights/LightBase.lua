--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Light = {}
Light.__index = Light

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(Light, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_onConn: RBXScriptConnection
}, Light)) & ParentComponent.Class
export type Component = typeof(Light) & ParentComponent.Component

function Light.new(instance: Instance) : Class
	local self = setmetatable({}, Light) :: Class
	self:_init(instance)

	return self
end

function Light._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
	
	self:Update()
	self._onConn = self.instance:GetAttributeChangedSignal("On"):Connect(function()
		self:Update()
	end)
end

function Light.Update(self: Class)
	if self.instance:GetAttribute("On") == nil then
		return
	end
	
	local on = self.instance:GetAttribute("On")
	
	for _, light in self.instance:GetDescendants() do
		if light:IsA("BasePart") and light.Name == "_neon" then
			light.Material = on and Enum.Material.Neon or Enum.Material.Glass
			continue
		end
		
		if not light:IsA("Light") then
			continue
		end
		
		light.Enabled = on
		if light.Parent and light.Parent:IsA("Attachment") and light.Parent.Parent and light.Parent.Parent:IsA("BasePart") then
			light.Parent.Parent.Material = on and Enum.Material.Neon or Enum.Material.Glass
		elseif light.Parent and light.Parent:IsA("BasePart") then
			light.Parent.Material = on and Enum.Material.Neon or Enum.Material.Glass
		end
	end
end

function Light.Destroy(self: Class)
	ParentComponent.Destroy(self)
	
	self._onConn:Disconnect()
end

return Light :: Component