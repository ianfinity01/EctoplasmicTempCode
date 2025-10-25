--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CONTROLLERS
local SurfaceGuiController = require(ReplicatedStorage.Controllers.SurfaceGuiController)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

local Textbox = {}
Textbox.__index = Textbox

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(Textbox, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_conn: EventEmitter.Connection,
	instance: TextBox
}, Textbox)) & ParentComponent.Class
export type Component = typeof(Textbox) & ParentComponent.Component

function Textbox.new(instance: Instance) : Class
	local self = setmetatable({}, Textbox) :: Class
	self:_init(instance)

	return self
end

function Textbox._init(self: Class, instance: Instance)
	if not instance:IsA("TextBox") then
		error(`{script.Name} should only be put on TextBoxes`)
	end
	
	ParentComponent._init(self, instance)
	
	self._conn = SurfaceGuiController.Clicked:Connect(function(target)
		if target ~= self.instance then
			return
		end
		self.instance:CaptureFocus()
	end)
end

function Textbox.Destroy(self: Class)
	ParentComponent.Destroy(self)
	
	self._conn:Disconnect()
end

return Textbox :: Component