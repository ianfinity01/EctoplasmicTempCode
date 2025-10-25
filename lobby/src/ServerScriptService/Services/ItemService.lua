--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local HTTPService = game:GetService("HttpService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)
local ItemManager = require(ReplicatedStorage.Modules.ItemManager)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Item = require(ServerScriptService.Classes.Core.Item)
local BaseItem = require(ReplicatedStorage.Classes.Core.ItemBase)
local Inventory = require(ReplicatedStorage.Classes.Core.Inventory)
local Placeable = require(ServerScriptService.Classes.Items.Base.Placeable)
local LockManager = require(ReplicatedStorage.Classes.Util.LockManager)

-- CONSTANTS
local GroundItems = game.Workspace.GroundItems

-- INITIALIZATION
local charConns = {} :: {[Player]: RBXScriptConnection}

-- SERVICE DEF
local ItemService = {
	Name = "ItemService",
	Client = {
		ItemCreated = Knit.CreateSignal(),
		ItemDestroyed = Knit.CreateSignal(),
		InventorySlotItemChanged = Knit.CreateSignal(),
		_setItemVelocity = Knit.CreateSignal()
	},
	_noCharLocks = {} :: {[Player]: LockManager.Lock}
}

-- TYPEDEF
export type Service = typeof(ItemService)

function ItemService.HandlePlayer(self: Service, plr: Player)
	local inventory = Inventory.GetPlayerInventory(plr)
	
	self._noCharLocks[plr] = inventory:FORCELockEmpty(false)
	
	if not plr.Character then
		self._noCharLocks[plr]:SetEnabled(true)
	end
	
	plr.CharacterRemoving:Connect(function(char)
		local inventory = Inventory.GetExistingPlayerInventory(plr)
		if inventory then
			inventory:DropAll()
			inventory:ReturnSlots()
			self._noCharLocks[plr]:SetEnabled(true)
		end
		
		if charConns[plr] then
			charConns[plr]:Disconnect()
			charConns[plr] = nil
		end
	end)
	
	plr.CharacterAdded:Connect(function(chr)
		self:_handleCharacter(plr, chr)
	end)
	
	if plr.Character then
		self:_handleCharacter(plr, plr.Character)
	end
end

function ItemService._handleCharacter(self: Service, plr: Player, chr: Model)
	local inventory = Inventory.GetExistingPlayerInventory(plr)
	if inventory then
		self._noCharLocks[plr]:SetEnabled(false)
	end

	local humanoid = chr:WaitForChild("Humanoid") :: Humanoid
	charConns[plr] = humanoid.Died:Once(function()
		local inventory = Inventory.GetExistingPlayerInventory(plr)
		if inventory then
			self._noCharLocks[plr]:SetEnabled(true)
		end
	end)
end

function ItemService.GiveInventoryItem(self: Service, inventory: Inventory.Class, item: Item.Class): boolean
	local plr = inventory:GetPlayer()
	if plr.Parent ~= Players then
		return false
	end
	
	local slot = inventory:GetFirstEmptySlot()
	if not slot then
		return false
	end
	
	if item:GetHolderPlayer() then
		return false
	end
	
	item:_setHolder(plr)
	slot:SetItem(item)
	
	self.Client.InventorySlotItemChanged:Fire(plr, slot:GetIndex(), item:GetModel())
	return true
end

function ItemService.Client:PickupItem(plr: Player, model: Model)
	if not model:HasTag("ItemPickup") then
		return
	end
	
	local item = ItemManager:GetItemByModel(model :: Item.ItemModel) :: Item.Class
	if not item then
		return
	end
	
	if item:IsHeld() or not item:CanPickup() then
		return
	end
	
	local inv = Inventory.GetExistingPlayerInventory(plr)
	if not inv then
		return
	end
	
	ItemService:GiveInventoryItem(inv, item)
end

function ItemService.Client:DropItem(plr: Player, ind: number, dir: Vector3)
	local inv = Inventory.GetExistingPlayerInventory(plr)
	if not inv then
		return
	end
	
	local chr = plr.Character
	if not chr then
		return
	end
	
	local head = chr:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	
	if inv:IsOverride() then
		return
	end
	
	local slot = inv:GetSlot(ind)
	if not slot then
		return
	end
	
	local item = slot:GetItem()
	if not item or not item:CanDrop() then
		return
	end
	
	local throwPos = head.Position - Vector3.new(0, 0.5, 0)
	
	local facingDir = dir
	if dir == Vector3.zero then
		facingDir = head.CFrame.LookVector
	end
	
	inv:Drop(ind, CFrame.lookAt(throwPos, throwPos + facingDir), dir)
end

function ItemService.HandlePlayerLeave(self: Service, plr: Player)
	local inventory = Inventory.GetPlayerInventoryDontCreate(plr)
	
	if inventory then
		inventory:DropAll()
	end
	
	if charConns[plr] then
		charConns[plr]:Disconnect()
		charConns[plr] = nil
	end
	
	task.wait()
	
	if inventory then
		inventory:Destroy()
	end
	
	if self._noCharLocks[plr] then
		self._noCharLocks[plr]:Remove()
		self._noCharLocks[plr] = nil
	end
end

function ItemService.KnitStart(self: Service)
	ItemManager.ItemCreated:Connect(function(item: Item.Class)
		local dat = {ItemManager:GetItemData(item)}
		self.Client.ItemCreated:FireAll(unpack(dat))
	end)
	ItemManager.ItemDestroyed:Connect(function(item: Item.Class)
		self.Client.ItemDestroyed:FireAll(item:GetUUID())
	end)
	
	for _, plr in Players:GetPlayers() do
		task.spawn(function()
			self:HandlePlayer(plr)
		end)
	end
	Players.PlayerAdded:Connect(function(plr)
		self:HandlePlayer(plr)
	end)
	Players.PlayerRemoving:Connect(function(plr)
		self:HandlePlayerLeave(plr)
	end)
	
	for _, item in GroundItems:GetChildren() do
		if not ItemManager:GetItemByModel(item) then
			local s, e = pcall(function()
				ItemManager:CreateItem(item.Name, item, nil, nil, item:GetAttributes())
			end)
			if not s then
				warn("Failed to create item from ground item:\n"..e)
			end
		end
	end
end

function ItemService._slotCleared(self: Service, inv: Inventory.Class, ind: number)
	self.Client.InventorySlotItemChanged:Fire(inv:GetPlayer(), ind, nil)
end

function ItemService.Client:RetrieveItems(plr: Player)
	return ItemManager:SerializeAll()
end

function ItemService.Client:RetrieveInventory(plr: Player)
	local inventory = Inventory.GetPlayerInventoryDontCreate(plr)
	
	if not inventory then
		error("Attempt to retrieve inventory after deletion!")
	end
	
	return inventory:GetSlotItemUUIDs()
end

function ItemService.Client:PlaceItem(plr: Player, cf: CFrame)
	local inventory = Inventory.GetExistingPlayerInventory(plr)
	
	if not inventory then
		return
	end
	
	local slot = inventory:GetHeldSlot()
	local item = slot:GetItem() :: Placeable.Class
	if not item or not item:IsA(Placeable) then return end
	
	if slot:IsOverride() then
		return
	end
	
	inventory:Drop(slot:GetIndex(), cf, Vector3.zero)
	item:Place(cf)
end

return ItemService