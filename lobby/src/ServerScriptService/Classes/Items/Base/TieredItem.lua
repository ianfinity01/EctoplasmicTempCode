--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local ServerScriptService = game:GetService('ServerScriptService')

-- CLASSES
local ParentClass = require(ServerScriptService.Classes.Core.Item)

-- CLASSES
local Assets = ReplicatedStorage.Assets

local TieredItem = {}
TieredItem.__index = TieredItem

setmetatable(TieredItem, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_tier: string
}, TieredItem)) & ParentClass.Class
export type Item = typeof(TieredItem) & ParentClass.Item
export type ItemModel = ParentClass.ItemModel

function TieredItem.new(model: ParentClass.ItemModel, uuid: string, plr: Player?, data: {[string]: any}?): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function TieredItem._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, data: {[string]: any}?)
	if not data or not data.Tier then
		error("No tier specified in creation of "..script.Name..". Data: {Tier: string}")
	end

	self._tier = data.Tier
	
	ParentClass._init(self, model, uuid, plr, data)
end

function TieredItem.SerializeValues(self: Class)
	local ret = ParentClass.SerializeValues(self)
	ret.Tier = self._tier

	return ret
end

return TieredItem