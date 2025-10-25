--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.Item) -- TODO: UPDATE

-- CLASSES
local Assets = ReplicatedStorage.Assets

local Item = {}
Item.__index = Item
Item.AnimationsFolder = Assets.Animations.Items.Default -- TODO: UPDATE

setmetatable(Item, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{

}, Item)) & ParentClass.Class
export type Item = typeof(Item) & ParentClass.Item

function Item.new(model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any}): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Item._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any})
	ParentClass._init(self, model, uuid, plr, serialized)
end

function Item.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end

	ParentClass.Equip(self)
end

function Item.Unequip(self: Class)
	if not self._equipped then
		return
	end

	ParentClass.Unequip(self)
end

return Item