--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local ItemManager = require(ReplicatedStorage.Modules.ItemManager)

-- CLASSES
local Item = require(ReplicatedStorage.Classes.Core.Item)

-- CONTROLLERS

local ItemPickup = {}
ItemPickup.__index = ItemPickup

local ParentComponent = require(ReplicatedStorage.ClientComponents.Interactable.InteractableBase)
setmetatable(ItemPickup, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	instance: Model
}, ItemPickup)) & ParentComponent.Class
export type Component = typeof(ItemPickup) & ParentComponent.Component

function ItemPickup.new(instance: Instance) : Class
	local self = setmetatable({}, ItemPickup) :: Class
	self:_init(instance)

	return self
end

function ItemPickup._init(self: Class, instance: Instance)	
	if not instance:IsA("Model") then
		error(`{script.Name} must be on Models.`)
	end
	
	ParentComponent._init(self, instance)
end

function ItemPickup.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

function ItemPickup.GetText(self: Class): string?
	local defaultText = ParentComponent.GetText(self)
	
	local item = ItemManager:GetItemByModel(self.instance :: Item.ItemModel) :: Item.Class
	if not item then
		return defaultText
	end

	return item:GetPickupText()
end

function ItemPickup.Interact(self: Class, castResult: RaycastResult)
	ParentComponent.Interact(self, castResult)
	
	local ItemService = Knit.GetService("ItemService")
	ItemService:PickupItem(self.instance)
end


return ItemPickup :: Component