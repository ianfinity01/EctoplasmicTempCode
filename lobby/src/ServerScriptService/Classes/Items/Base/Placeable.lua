--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local ServerScriptService = game:GetService('ServerScriptService')

-- CLASSES
local ParentClass = require(ServerScriptService.Classes.Items.Base.TieredItem)
local Inventory = require(ReplicatedStorage.Classes.Core.Inventory)
local ReplicatedValue = require(ReplicatedStorage.Classes.Util.Net.ReplicatedValue)

-- CLASSES
local Assets = ReplicatedStorage.Assets

local Placeable = {}
Placeable.__index = Placeable

setmetatable(Placeable, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_placed: ReplicatedValue.Class<boolean>
}, Placeable)) & ParentClass.Class
export type Item = typeof(Placeable) & ParentClass.Item
export type ItemModel = ParentClass.ItemModel

function Placeable.new(model: ParentClass.ItemModel, uuid: string, plr: Player?, data: {[string]: any}?): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Placeable._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, data: {[string]: any}?)
	self._placed = ReplicatedValue.new(uuid.."_placed", false)

	ParentClass._init(self, model, uuid, plr, data)
end

function Placeable.Place(self: Class, target: CFrame)
	if self._holderPlr:Get() then
		return
	end

	self._primaryPart.CFrame = target
	self._placed:Set(true)
end

function Placeable._handleNewHolderPlr(self: Class, plr: Player?)
	ParentClass._handleNewHolderPlr(self, plr)

	if plr then
		self._placed:Set(false)
	end
end

function Placeable.SerializeValues(self: Class)
	local ret = ParentClass.SerializeValues(self)
	ret.Placed = self._placed:Get()

	return ret
end

function Placeable.Destroy(self: Class)
	ParentClass.Destroy(self)
	self._placed:Destroy()
end

return Placeable