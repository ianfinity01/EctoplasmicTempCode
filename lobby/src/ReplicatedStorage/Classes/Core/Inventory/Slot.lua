--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local SyncedValue = require(ReplicatedStorage.Classes.Util.Net.SyncedValue)
local ReplicatedValue = require(ReplicatedStorage.Classes.Util.Net.ReplicatedValue)
local Item = require(ReplicatedStorage.Classes.Core.ItemBase)

local Slot = {}
Slot.__index = Slot

setmetatable(Slot, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_ind: number,
	_item: Item.Class?,
	_override: boolean,
	changed: EventEmitter.Class<Item.Class?>,
	_destroyConn: EventEmitter.Connection
}, Slot)) & ParentClass.Class

function Slot.new(ind: number, item: Item.Class?, override: boolean): Class
	local self = setmetatable({}, Slot) :: Class
	self:_init(ind, item, override)

	return self
end

function Slot._init(self: Class, ind: number, item: Item.Class?, override: boolean)
	ParentClass._init(self)
	
	self._ind = ind
	self._item = item
	self._override = override
	self.changed = EventEmitter.new()
	self._destroyConn = Item.ItemDestroyed:Connect(function(destroyedItem)
		if destroyedItem == self._item then
			self:SetItem(nil)
		end
	end)
end

function Slot.SetItem(self: Class, item: Item.Class?)
	if self._item == item then
		return
	end
	self._item = item
	self.changed:Fire(item)
end

function Slot.GetItem(self: Class): Item.Class?
	return self._item
end

function Slot.GetIndex(self: Class): number
	return self._ind
end

function Slot.IsOverride(self: Class): boolean
	return self._override
end

function Slot.Destroy(self: Class)
	self.changed:Destroy()
	self._destroyConn:Disconnect()
end

return Slot