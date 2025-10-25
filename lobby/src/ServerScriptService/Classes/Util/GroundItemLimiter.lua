--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local ServerScriptService = game:GetService("ServerScriptService")

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local Item = require(ServerScriptService.Classes.Core.Item)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local ItemManager = require(ReplicatedStorage.Modules.ItemManager)

-- KNIT SERVICES
local ItemService = require(ServerScriptService.Services.ItemService)

local ItemLimiter = {}
ItemLimiter.Limiters = {} :: {Class}
ItemLimiter.__index = ItemLimiter

setmetatable(ItemLimiter, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_maxItems: number,
	_objs: {Item.Class},
	_registers: {[Item.Class]: true},
	_conns: {[Item.Class]: EventEmitter.Connection},
	_addCondition: (item: Item.Class) -> (boolean)
}, ItemLimiter)) & ParentClass.Class

function ItemLimiter.new(maxItems: number, additionCondition: (Item.Class) -> (boolean)): Class
	local self = setmetatable({}, ItemLimiter) :: Class
	self:_init(maxItems, additionCondition)
	
	return self
end

function ItemLimiter._init(self: Class, maxItems: number, additionCondition: (Item.Class) -> (boolean))
	ParentClass._init(self)
	
	self._addCondition = additionCondition
	self._maxItems = maxItems
	self._objs = {}
	self._registers = {}
	self._conns = {}
	
	table.insert(ItemLimiter.Limiters, self)
end

function ItemLimiter._addItem(self: Class, item: Item.Class)
	if not self._addCondition(item) then
		return
	end
	
	if self._conns[item] then
		return
	end
	
	self._conns[item] = item.holderChanged:Connect(function()
		self:_handleItemChange(item)
	end)
	self:_handleItemChange(item)
end

function ItemLimiter._removeItem(self: Class, item: Item.Class)
	if not self._conns[item] then
		return
	end
	
	self._conns[item]:Disconnect()
	self._conns[item] = nil
	
	if self._registers[item] then
		self._registers[item] = nil
		local ind = table.find(self._objs, item)
		if ind then
			table.remove(self._objs, ind)
		end
	end
end

function ItemLimiter._handleItemChange(self: Class, item: Item.Class)
	if item:GetHolderPlayer() then
		if not self._registers[item] then
			return
		end
		self._registers[item] = nil
		local ind = table.find(self._objs, item)
		if ind then
			table.remove(self._objs, ind)
		end
	else
		if self._registers[item] then
			return
		end
		self._registers[item] = true
		table.insert(self._objs, item)
		self:_removeOverflow()
	end
end

function ItemLimiter.GetNumItems(self: Class)
	return #self._objs
end

function ItemLimiter.IsAtMax(self: Class)
	return self:GetNumItems() >= self:GetMax()
end

function ItemLimiter.GetMax(self: Class)
	return self._maxItems
end

function ItemLimiter.SetMax(self: Class, newMax: number)
	if newMax <= 0 then
		error("NewMax must be > 0")
	end
	
	self._maxItems = newMax
	
	self:_removeOverflow()
end

function ItemLimiter._removeOverflow(self: Class)
	while self:GetNumItems() > self:GetMax() do
		self:RemoveOldestItem()
	end
end

function ItemLimiter.RemoveOldestItem(self: Class)
	local obj = self._objs[1]
	self._registers[obj] = nil
	table.remove(self._objs, 1)
	obj:GetModel():Destroy()
	obj:Destroy()
end

function ItemLimiter.DescendantCondition(ancestorClass: ParentClass.GenericClass): (Item.Class) -> (boolean)
	return function(item)
		return item:IsA(ancestorClass)
	end
end

function ItemLimiter.ChildCondition(parentClass: ParentClass.GenericClass): (Item.Class) -> (boolean)
	return function(item)
		return getmetatable(item) == parentClass
	end
end

function ItemLimiter.Destroy(self: Class)
	local ind = table.find(ItemLimiter.Limiters, self)
	if ind then
		table.remove(ItemLimiter.Limiters, ind)
	end
	
	for item, conn in self._conns do
		(conn :: EventEmitter.Connection):Disconnect()
		self._conns[item :: Item.Class] = nil
	end
end

function ItemLimiter._handleItemCreated(item: Item.Class)
	for _, limiter in ItemLimiter.Limiters do
		limiter:_addItem(item)
	end
end

function ItemLimiter._handleItemDestroyed(item: Item.Class)
	for _, limiter in ItemLimiter.Limiters do
		(limiter):_removeItem(item)
	end
end

Knit.OnStart():andThen(function()
	ItemManager.ItemCreated:Connect(function(item: Item.Class)
		ItemLimiter._handleItemCreated(item)
	end)

	ItemManager.ItemDestroyed:Connect(function(item: Item.Class)
		ItemLimiter._handleItemDestroyed(item)
	end)

	for _, item in ItemManager.Items do
		ItemLimiter._handleItemCreated(item :: Item.Class)
	end
end)

return ItemLimiter