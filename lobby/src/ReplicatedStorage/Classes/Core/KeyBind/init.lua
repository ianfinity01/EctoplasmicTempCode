--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local CAS = game:GetService("ContextActionService")
local ParentClass = require(ReplicatedStorage.BaseClass)
local Key = require(script.Key)

local KeyBind = {}
KeyBind.__index = KeyBind
KeyBind.AllDisabled = false
KeyBind.Key = Key
setmetatable(KeyBind, ParentClass)

-- TYPEDEF
export type Class = typeof(setmetatable({}::{
	_name: string,
	_keys: {Key.Class},
	_downs: {[Key.Class]: boolean},
	_isDown: boolean,
	_unbinds: {()->()},
	pressed: EventEmitter.Class<>,
	released: EventEmitter.Class<>,
	keysChanged: EventEmitter.Class<>
}, KeyBind)) & ParentClass.Class
export type Key = Key.Class
export type RenderedKey = Key.Rendered

function KeyBind.new(name: string, keys: {Key.Class}): Class
	local self = setmetatable({}, KeyBind) :: Class
	self:_init(name, keys)
	
	return self
end

function KeyBind._init(self: Class, name: string, keys: {Key.Class})	
	ParentClass._init(self)
	
	self._unbinds = {}
	self._name = name
	self._keys = keys
	self._downs = {}
	self._isDown = false
	self.pressed = EventEmitter.new()
	self.released = EventEmitter.new()
	self.keysChanged = EventEmitter.new()

	self:ReloadBinds()
end

function KeyBind._shouldBeDown(self: Class)
	for _, d in pairs(self._downs) do
		if d then
			return true
		end
	end

	return false
end

function KeyBind:IsDown()
	return self._isDown
end

function KeyBind.ReloadBinds(self: Class)
	for _, unbind in self._unbinds do
		unbind()
	end

	self._downs = {}
	self._unbinds = {}

	if self._isDown then
		self.released:Fire()
		self._isDown = false
	end

	for _, key in self._keys do
		key:Bind(function(state, object)
			self:_action(key, state, object)
		end)
		table.insert(self._unbinds, function()
			key:Unbind()
		end)
	end
end

function KeyBind.Render(self: Class): Key.Rendered
	local key = self._keys[1]
	if key then
		return key:Render()
	end
	
	local ret = script.Key.BIND:Clone()
	ret.Text = "[N/A]"
	return ret
end

function KeyBind._action(self: Class, key: Key.Class, state: Enum.UserInputState, object: InputObject)
	if state == Enum.UserInputState.Begin then
		if not KeyBind.AllDisabled then
			self._downs[key] = true
		end
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		self._downs[key] = false
	end
	local oldDown = self._isDown
	self._isDown = self:_shouldBeDown()
	if oldDown ~= self._isDown then
		if self._isDown then
			self.pressed:Fire()
		else
			self.released:Fire()
		end
	end
end

function KeyBind.RemoveKey(self: Class, key: Key.Class)
	local ind = table.find(self._keys, key)
	if not ind then
		return
	end
	table.remove(self._keys, ind)
	self:ReloadBinds()
	self.keysChanged:Fire()
end

function KeyBind.AddKey(self: Class, key: Key.Class)
	if table.find(self._keys, key) then
		return
	end
	table.insert(self._keys, key)
	self:ReloadBinds()
	self.keysChanged:Fire()
end

function KeyBind.SetKeys(self: Class, newKeys: {Key.Class})
	while #self._keys > 0 do
		table.remove(self._keys, 1)
	end
	for i, key in pairs(newKeys) do
		table.insert(self._keys, key)
	end
	self:ReloadBinds()
	self.keysChanged:Fire()
end

function KeyBind.GetName(self: Class): string
	return self._name
end

function KeyBind.GetKeys(self: Class): {Key.Class}
	local ret = {}

	for i, k in pairs(self._keys) do ret[i] = k end

	return ret
end

return KeyBind