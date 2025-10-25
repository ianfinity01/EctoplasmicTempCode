--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local Inventory = require(ReplicatedStorage.Classes.Core.Inventory)
local Cup = require(ReplicatedStorage.Classes.Items.Misc.Cup)
local PlayerData = require(ReplicatedStorage.Classes.Data.PlayerData)

-- CONTROLLERS
local ChatController = require(ReplicatedStorage.Controllers.ChatController)

local CoffeeSource = {}
CoffeeSource.__index = CoffeeSource

local ParentComponent = require(ReplicatedStorage.ClientComponents.Interactable.InteractableBase)
setmetatable(CoffeeSource, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{

}, CoffeeSource)) & ParentComponent.Class
export type Component = typeof(CoffeeSource) & ParentComponent.Component

function CoffeeSource.new(instance: Instance) : Class
	local self = setmetatable({}, CoffeeSource) :: Class
	self:_init(instance)

	return self
end

function CoffeeSource._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
end

function CoffeeSource.GetText(self: Class)
	return "Make Coffee"
end

function CoffeeSource.Interact(self: Class, castRes: RaycastResult)
	local ComponentService = Knit.GetService("ComponentService")
	
	local inv = Inventory.GetExistingPlayerInventory()
	if not inv then
		return
	end

	local heldSlot = inv:GetHeldSlot()
	local item = heldSlot:GetItem()

	if not item or not item:IsA(Cup) then
		ChatController:ShowError("You must be holding an empty cup to use this")
		return
	end

	local cup = item :: Cup.Class
	
	ComponentService:Send(self.instance, script.Name)
end

function CoffeeSource.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return CoffeeSource :: Component