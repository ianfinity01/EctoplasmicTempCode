--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil = require(ReplicatedStorage.Enums.Util)

-- CONSTANTS
local plr = Players.LocalPlayer
local mouse = plr:GetMouse()

local Key = {}
Key.__index = Key

Key.KeyImages = {
	[Enums.Key.LeftButton] = "rbxassetid://18834269560",
	[Enums.Key.RightButton] = "rbxassetid://18834549094",
	[Enums.Key.ScrollButton] = "rbxassetid://18834548854",
	[Enums.Key.ScrollUp] = "rbxassetid://18834549375",
	[Enums.Key.ScrollDown] = "rbxassetid://18834549618"
}

setmetatable(Key, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_button: Enum.KeyCode | Enums.Key,
	_name: string,
	_bindConn: {RBXScriptConnection}?
}, Key)) & ParentClass.Class
export type Rendered = (TextLabel & {
	ImageLabel & {
		UIAspectRatioConstraint: UIAspectRatioConstraint
	}
}) | TextLabel

function Key.new(button: Enum.KeyCode | Enums.Key): Class
	local self = setmetatable({}, Key) :: Class
	self:_init(button)

	return self
end

function Key._init(self: Class, button: Enum.KeyCode | Enums.Key)
	ParentClass._init(self)
	
	self._button = button
	if typeof(button) == "EnumItem" then
		self._name = button.Name
	else
		self._name = EnumUtil.GetItemName(Enums.Key, button)
	end
end

function Key.Bind(self: Class, callback: (Enum.UserInputState, InputObject)->())
	if typeof(self._button) == "EnumItem" then
		ContextActionService:BindAction(self._name, function(_, state, obj)
			callback(state, obj)
		end, false, self._button)
	else
		if self._bindConn then
			for _, conn in self._bindConn do
				conn:Disconnect()
			end
			self._bindConn = nil
		end
		
		self._bindConn = {
			UserInputService.InputBegan:Connect(function(obj, proc)
				if proc then
					return
				end

				if self:IsValid(obj) then
					callback(Enum.UserInputState.Begin, obj)
				end
			end),
			UserInputService.InputChanged:Connect(function(obj, proc)
				if proc then
					return
				end

				if self:IsValid(obj) then
					callback(obj.UserInputState, obj)
				end
			end),
			UserInputService.InputEnded:Connect(function(obj, proc)
				if proc then
					return
				end

				if self:IsValid(obj) then
					callback(Enum.UserInputState.End, obj)
				end
			end)
		}
	end
end

function Key.IsValid(self: Class, obj: InputObject)
	return (self._button == Enums.Key.LeftButton and obj.UserInputType == Enum.UserInputType.MouseButton1)
		or (self._button == Enums.Key.RightButton and obj.UserInputType == Enum.UserInputType.MouseButton2)
		or (self._button == Enums.Key.ScrollButton and obj.UserInputType == Enum.UserInputType.MouseButton3)
		or (self._button == Enums.Key.ScrollUp and obj.UserInputType == Enum.UserInputType.MouseWheel and obj.Position.Z > 0)
		or (self._button == Enums.Key.ScrollDown and obj.UserInputType == Enum.UserInputType.MouseWheel and obj.Position.Z < 0)
end

function Key.Unbind(self: Class)
	if typeof(self._button) == "EnumItem" then
		ContextActionService:UnbindAction(self._name)
	elseif self._bindConn then
		for _, conn in self._bindConn do
			conn:Disconnect()
		end
		self._bindConn = nil
	end
end

function Key.Render(self: Class): Rendered
	if typeof(self._button) == "EnumItem" then
		local ret = script.BIND:Clone()
		ret.Text = `[{self._name}]`
		return ret
	else
		local ret = script.IMAGE_BIND:Clone()
		ret.ImageLabel.Image = Key.KeyImages[self._button]
		return ret
	end
end

function Key.GetButton(self: Class)
	return self._button
end

return Key