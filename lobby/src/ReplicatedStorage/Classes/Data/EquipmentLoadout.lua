--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- MODULES
local Equipment = require(ReplicatedStorage.Data.Equipment)

local Loadout = {}
Loadout.__index = Loadout

setmetatable(Loadout, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_data: Serialized,
	changed: EventEmitter.Class<>
}, Loadout)) & ParentClass.Class
export type Serialized = {
	[Equipment.EquipmentName]: string
}

function Loadout.new(serialized: Serialized?): Class
	local self = setmetatable({}, Loadout) :: Class
	self:_init(serialized)

	return self
end

function Loadout.Serialize(self: Class): Serialized
	return table.clone(self._data)
end

function Loadout._init(self: Class, serialized: Serialized?)
	ParentClass._init(self)
	
	self.changed = EventEmitter.new()
	self:Load(serialized)
end

function Loadout.Load(self: Class, serialized: Serialized?)
	self._data = serialized and table.clone(serialized) or {}
	self.changed:Fire()
end

function Loadout.HasItem(self: Class, item: Equipment.EquipmentName): boolean
	return not not self._data[item]
end

function Loadout.GetItemTier(self: Class, item: Equipment.EquipmentName): string?
	return self._data[item]
end

function Loadout.AddItem(self: Class, item: Equipment.EquipmentName, tier: string)
	if self._data[item] == tier then
		return
	end
	
	self._data[item] = tier
	self.changed:Fire()
end

function Loadout.RemoveItem(self: Class, item: Equipment.EquipmentName)
	if not self._data[item] then
		return
	end
	
	self._data[item] = nil
	self.changed:Fire()
end

function Loadout.CalculatePrice(self: Class): number
	local total = 0
	for item, tier in self._data do
		total += Equipment[item].Tiers[tier].Price
	end
	return total
end

return Loadout