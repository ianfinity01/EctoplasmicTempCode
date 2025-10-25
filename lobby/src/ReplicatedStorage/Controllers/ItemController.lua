--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local Item = require(ReplicatedStorage.Classes.Core.Item)
local BaseItem = require(ReplicatedStorage.Classes.Core.ItemBase)
local Inventory = require(ReplicatedStorage.Classes.Core.Inventory)
local Flashlight = require(ReplicatedStorage.Classes.Items.Equipment.Flashlight)

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Enums = require(ReplicatedStorage.Enums)
local ItemManager = require(ReplicatedStorage.Modules.ItemManager)

-- CONSTANTS
local player = Players.LocalPlayer

-- CONTROLLERS
local KeybindController = require(ReplicatedStorage.Controllers.KeyBindController)
local CameraController = require(ReplicatedStorage.Controllers.CameraController)

-- INITIALIZATION


-- CONTROLLER DEF
local ItemController = {
	Name = "ItemController"
}

-- TYPE DEF
export type Controller = typeof(ItemController)

function ItemController.CreateItemFromData(self: Controller, className: string, model: BaseItem.ItemModel, uuid: string, holderPlr: Player?, serialization: {[string]: any}): Item.Class
	local existingItem = ItemManager:GetItemByUUID(uuid) :: Item.Class?
	if existingItem then
		return existingItem
	end
	return ItemManager:CreateItem(className, model, uuid, holderPlr, serialization) :: Item.Class
end

function ItemController.KnitStart(self: Controller)
	local ItemService = Knit.GetService("ItemService")
	for _, itemDat in ItemService:RetrieveItems():expect() do
		task.spawn(function()
			ItemController:CreateItemFromData(unpack(itemDat))
		end)
	end
	ItemService.ItemCreated:Connect(function(className: string, model: BaseItem.ItemModel, uuid: string, holderPlr: Player?, serialization: {[string]: any})
		ItemController:CreateItemFromData(className, model, uuid, holderPlr, serialization)
	end)
	ItemService.ItemDestroyed:Connect(function(uuid: string)
		local item = ItemManager:GetItemByUUID(uuid)
		if not item then
			warn("Server called for item deletion, item did not exist. UUID: "..uuid)
			return
		end
		item:Destroy()
	end)
	ItemService.InventorySlotItemChanged:Connect(function(slotInd: number, model: Item.ItemModel?)
		local inv = Inventory.GetPlayerInventory()
		local slot = inv:GetSlot(slotInd)
		local item = model and ItemManager:GetItemByModel(model)
		if slot and (not model or item) then
			slot:SetItem(item)
		end
	end)	
	local myInventory = Inventory.GetPlayerInventory()
	
	local phoneBind = KeybindController:GetKeybind(Enums.KeyBind.Phone)
	phoneBind.pressed:Connect(function()
		local ind = table.find(Inventory.Config.OverrideSlots, "Phone") or table.find(Inventory.Config.OverrideSlots, "CameraFeed")
		if not ind then
			return
		end
		myInventory:SetOverride(ind)
	end)
	
	local one = KeybindController:GetKeybind(Enums.KeyBind.InventorySlot1)
	local two = KeybindController:GetKeybind(Enums.KeyBind.InventorySlot2)
	local three = KeybindController:GetKeybind(Enums.KeyBind.InventorySlot3)
	
	one.pressed:Connect(function()
		myInventory:SetSlot(1)
		myInventory:SetOverride(0)
	end)
	two.pressed:Connect(function()
		myInventory:SetSlot(2)
		myInventory:SetOverride(0)
	end)
	three.pressed:Connect(function()
		myInventory:SetSlot(3)
		myInventory:SetOverride(0)
	end)
	
	local toggleFlashlight = KeybindController:GetKeybind(Enums.KeyBind.ToggleFlashlight)
	toggleFlashlight.pressed:Connect(function()
		for slotInd = 1, Inventory.Config.NumSlots do
			local slot = myInventory:GetSlot(slotInd)
			local item = slot:GetItem()
			if item and item:IsA(Flashlight) then
				(item :: Flashlight.Class):Toggle()
			end
		end
	end)
	
	local drop = KeybindController:GetKeybind(Enums.KeyBind.DropItem)
	drop.pressed:Connect(function()
		if myInventory:IsOverride() then
			return
		end
		
		local item = myInventory:GetHeldSlot():GetItem()
		if not item or not item:CanDrop() then
			return
		end
		
		ItemService:DropItem(myInventory:GetHeldSlot():GetIndex(), CameraController.MainCamera.cam.CFrame.LookVector)
	end)
	
	local book = KeybindController:GetKeybind(Enums.KeyBind.SpellBook)
	book.pressed:Connect(function()
		myInventory:SetOverride(3)
	end)
	
	ItemService._setItemVelocity:Connect(function(prt: BasePart, velocity: Vector3)
		prt.AssemblyLinearVelocity = velocity
	end)
end

return ItemController