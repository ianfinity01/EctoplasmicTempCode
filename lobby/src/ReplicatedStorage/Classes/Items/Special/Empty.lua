--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.Item)

-- CLASSES
local Assets = ReplicatedStorage.Assets

local Empty = {}
Empty.__index = Empty
Empty.AnimationsFolder = Assets.Animations.Items.Empty

setmetatable(Empty, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{

}, Empty)) & ParentClass.Class
export type Item = typeof(Empty) & ParentClass.Item

function Empty.new(model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any}): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Empty._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any})
	ParentClass._init(self, model, uuid, plr, serialized)
end

function Empty.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end
	
	ParentClass.Equip(self)
end

function Empty.Unequip(self: Class)
	if not self._equipped then
		return
	end
	
	ParentClass.Unequip(self)
end

return Empty