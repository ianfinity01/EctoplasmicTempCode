--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.Item)

local TieredItem = {}
TieredItem.__index = TieredItem

setmetatable(TieredItem, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_tier: string
}, TieredItem)) & ParentClass.Class
export type Item = typeof(TieredItem) & ParentClass.Item
export type ItemModel = ParentClass.ItemModel

function TieredItem.new(): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function TieredItem._init(self: Class, model: ParentClass.ItemModel, uuid: string, holderPlr: Player?, serialized: {[string]: any})
	if not serialized.Tier then
		error("No tier specified in creation of "..script.Name..". SerializedValues: {Tier: string}")
	end

	self._tier = serialized.Tier

	ParentClass._init(self, model, uuid, holderPlr, serialized)
end

function TieredItem.GetPickupText(self: Class)
	return ParentClass.GetPickupText(self) .. ` ({self._tier})`
end

function TieredItem.SerializeValues(self: Class)
	local ret = ParentClass.SerializeValues(self)
	ret.Tier = self._tier

	return ret
end

function TieredItem.GetTier(self: Class)
	return self._tier
end

return TieredItem