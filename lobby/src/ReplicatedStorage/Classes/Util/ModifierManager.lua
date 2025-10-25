--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

local Manager = {}
Manager.__index = Manager
setmetatable(Manager, ParentClass)

local Modifier = {}
Modifier.__index = Modifier
setmetatable(Modifier, ParentClass)

Manager.Modifier = Modifier

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_base: number,
	_modifiers: {[number]: Modifier},
	_value: number,
	_dirty: boolean,
	changed: EventEmitter.Class<>
}, Manager)) & ParentClass.Class
export type Modifier = typeof(setmetatable({} :: {
	_value: number,
	_modifType: Enums.ModifierType,
	_manager: Class,
	_multiplys: boolean
}, Modifier)) & ParentClass.Class

function Manager.new(base: number): Class
	local self = setmetatable({}, Manager) :: Class
	self:_init(base)	
	
	return self
end

function Manager._init(self: Class, base: number)
	self.changed = EventEmitter.new()
	self._base = base
	self._value = base
	self._modifiers = {}
	self._dirty = false
	
	ParentClass._init(self)
end

function Manager._changed(self: Class)
	self._dirty = true
	self.changed:Fire()
end

function Manager._calcValue(self: Class): number
	local val = self._base
	for _, modifier in self._modifiers do
		val = (modifier :: Modifier):Apply(val)
	end
	return val
end

function Manager.GetValue(self: Class)
	if self._dirty then
		self._value = self:_calcValue()
		self._dirty = false
	end
	return self._value
end

function Manager.Destroy(self: Class)
	self.changed:Destroy()
end

function Manager.AddModifier(self: Class, value: number, modifType: Enums.ModifierType): Modifier
	local modifier: Modifier = setmetatable({}, Modifier) :: Modifier
	modifier:_init(self, value, modifType)
	
	return modifier
end

function Manager.GetBase(self: Class): number
	return self._base
end

function Manager.SetBase(self: Class, newBase: number)
	if self._base == newBase then
		return
	end
	
	self._base = newBase
	self:_changed()
end

function Modifier._init(self: Modifier, manager: Class, value: number, modifType: Enums.ModifierType)
	self._modifType = modifType
	self._value = value
	self._manager = manager
	self._multiplys = self._modifType == Enums.ModifierType.Multiply or self._modifType == Enums.ModifierType.PostAddMult
	
	local added = false
	for i = 1, #manager._modifiers do
		if self._modifType >= manager._modifiers[i]._modifType then
			table.insert(manager._modifiers, i, self)
			added = true
		end
	end

	if not added then
		table.insert(manager._modifiers, self)
	end	

	manager:_changed()
end

function Modifier.Remove(self: Modifier)
	local ind = table.find(self._manager._modifiers, self)
	if ind then
		table.remove(self._manager._modifiers, ind)
		self._manager:_changed()
	end
end

function Modifier.GetValue(self: Modifier): number
	return self._value
end

function Modifier.GetManager(self: Modifier): Class
	return self._manager
end

function Modifier.GetType(self: Modifier): Enums.ModifierType
	return self._modifType
end

function Modifier.SetValue(self: Modifier, value: number)
	if self._value == value then
		return
	end
	
	self._value = value
	self._manager:_changed()
end

function Modifier.Apply(self: Modifier, value: number): number
	if self._multiplys then
		return value * self._value
	else
		return value + self._value
	end
end

return Manager