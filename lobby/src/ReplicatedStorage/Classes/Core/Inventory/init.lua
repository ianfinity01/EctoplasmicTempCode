--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Places = require(ReplicatedStorage.Data.Places)
local ItemManager = require(ReplicatedStorage.Modules.ItemManager)

-- CONSTANTS
local Assets = ReplicatedStorage.Assets

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local SyncedValue = require(ReplicatedStorage.Classes.Util.Net.SyncedValue)
local ReplicatedValue = require(ReplicatedStorage.Classes.Util.Net.ReplicatedValue)
local Slot = require(script.Slot)
local Item = require(ReplicatedStorage.Classes.Core.ItemBase)
local ReplicatedLockManager = require(ReplicatedStorage.Classes.Util.Net.ReplicatedLockManager)
local PlayerLockManager = require(ReplicatedStorage.Classes.Util.Net.PlayerLockManager)

local Inventory = {}
Inventory.__index = Inventory
Inventory.Inventories = {} :: {[Player]: Class}
Inventory.PreparingInventories = {} :: {[Player]: boolean}
Inventory.Config = {
	NumSlots = if game.PlaceId == Places.Appartment then 1 else 3,
	OverrideSlots = (if game.PlaceId == Places.Appartment then {
		"Empty",
		"Phone",
		"PacifySpell"
	} else {
			"Empty",
			"CameraFeed"
		}) :: {string},
	ThrowSpeed = 25
}
Inventory.InventoryCreated = EventEmitter.new() :: EventEmitter.Class<Class>

setmetatable(Inventory, ParentClass)

local function isClient()
	return RunService:IsClient()
end

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_slots: {Slot.Class},
	_overrides: {Slot.Class},
	_slotInd: SyncedValue.Class<number>,
	_overrideInd: SyncedValue.Class<number>,
	_player: Player,
	_slotConn: EventEmitter.Connection?,
	_indConn: EventEmitter.Connection,
	_overrideIndConn: EventEmitter.Connection,
	_selectedSlot: Slot.Class,
	_selectedItem: Item.Class?,
	_lastRootCF: CFrame,
	_plrConn: RBXScriptConnection,
	_rootConn: RBXScriptConnection?,
	_emptyForce: PlayerLockManager.Class,
	_emptyConn: EventEmitter.Connection
}, Inventory)) & ParentClass.Class

function Inventory.new(player: Player?): Class
	local self = setmetatable({}, Inventory) :: Class
	self:_init(player)

	return self
end

function Inventory._init(self: Class, player: Player?)
	if Inventory.PreparingInventories[player or Players.LocalPlayer] then
		error("An inventory is already being prepared for this player!")
	end

	if Inventory.Inventories[player or Players.LocalPlayer] then
		error("An inventory already exists for this player!")
	end

	ParentClass._init(self)

	if not player and not isClient() then
		error("Player must be specified in the creation of an inventory on the server.")
	end

	Inventory.PreparingInventories[player or Players.LocalPlayer] = true

	self._player = player or Players.LocalPlayer
	self._slots = {}
	self._overrides = {}
	self._lastRootCF = CFrame.new()

	task.spawn(function()
		self:_chrChanged(self._player.Character)
	end)
	self._plrConn = self._player.CharacterAdded:Connect(function(chr)
		self:_chrChanged(chr)
	end)

	local backpack = self._player:FindFirstChild("Inventory") :: Folder or Instance.new("Folder", self._player)
	backpack.Name = "Inventory"

	self._emptyForce = PlayerLockManager.new(self._player.UserId.."_emptyLock", self._player)
	local existingItems = RunService:IsClient() and Knit.GetService("ItemService"):RetrieveInventory():expect() or {}

	for i = 1, Inventory.Config.NumSlots do
		local item = nil
		local existingUUID = existingItems[i]
		if existingUUID then
			item = ItemManager:GetItemByUUIDWait(existingUUID)
		end

		local slot = Slot.new(i, item, false)
		self._slots[i] = slot
	end

	if RunService:IsServer() then		
		for ind, itemName in Inventory.Config.OverrideSlots do
			local model = Assets.Models.ItemModels[itemName]

			model = model:Clone()
			model.Parent = backpack

			local item = ItemManager:CreateItem(itemName, model, `{self._player.UserId}_override_{ind}`, self._player)
			self._overrides[ind] = Slot.new(ind, item, true)
		end

		local model = Assets.Models.ItemModels.Empty:Clone()
		model.Parent = backpack

		local emptyItem = ItemManager:CreateItem("Empty", model, self._player.UserId.."_emptyItem", self._player)
		emptyItem:LockSwapping() -- the lock wont be garbage collected so just keep it locked
		self._overrides[-1] = Slot.new(-1, emptyItem, true)
	else
		for ind, itemName in Inventory.Config.OverrideSlots do
			local uuid = `{self._player.UserId}_override_{ind}`
			local item = ItemManager:GetItemByUUIDWait(uuid)
			self._overrides[ind] = Slot.new(ind, item, true)
		end
		self._overrides[-1] = Slot.new(-1, ItemManager:GetItemByUUIDWait(self._player.UserId.."_emptyItem"), true)
	end

	self._slotInd = SyncedValue.new(tostring(self._player.UserId).."_slotInd", 1, function(val, plr, ind)
		return (self:CanSwap() or (self:IsOverride() and self:CanNonOverrideSwap())) and typeof(ind) == "number" and ind % 1 == 0 and ind >= 1 and ind <= Inventory.Config.NumSlots, ind
	end, function(val, plr)
		return plr == self._player
	end)
	self._overrideInd = SyncedValue.new(tostring(self._player.UserId).."_overrideInd", 0, function(val, plr, ind)
		return self:CanSwap() and typeof(ind) == "number" and ind % 1 == 0 and ind >= 0 and ind <= #Inventory.Config.OverrideSlots, ind
	end, function(val, plr)
		return plr == self._player
	end)

	self:_updateSelectedSlot()

	self._indConn = self._slotInd.changed:Connect(function()
		self:_updateSelectedSlot()
	end)
	self._overrideIndConn = self._overrideInd.changed:Connect(function()
		self:_updateSelectedSlot()
	end)

	self._emptyConn = self._emptyForce.changed:Connect(function()
		self:_updateSelectedSlot()
	end)

	Inventory.PreparingInventories[self._player] = nil
	Inventory.Inventories[self._player] = self
	Inventory.InventoryCreated:Fire(self)
end

function Inventory.CanSwap(self: Class): boolean
	local slot = self:GetHeldSlot()
	local item = slot:GetItem()
	if not item then
		return true
	end
	return not item._allowSwapping:IsLocked()
end

function Inventory._chrChanged(self: Class, chr: Model?)
	if self._rootConn then
		self._rootConn:Disconnect()
		self._rootConn = nil
	end

	if chr then
		local root = chr:WaitForChild("HumanoidRootPart") :: BasePart
		self._lastRootCF = root.CFrame
		self._rootConn = RunService.Heartbeat:Connect(function()
			self._lastRootCF = root.CFrame
		end)
	end
end

function Inventory.GetPlayer(self: Class): Player
	return self._player
end

function Inventory.GetOverrideInd(self: Class): number
	if self._emptyForce:IsLocked() then
		return -1
	end
	return self._overrideInd:Get()
end

function Inventory.GetInd(self: Class): number
	return self._slotInd:Get()
end

function Inventory._updateSelectedSlot(self: Class)
	local oldSlot = self._selectedSlot
	local overrideInd = self:GetOverrideInd()
	local slotInd = self:GetInd()
	self._selectedSlot = (overrideInd ~= 0 and self._overrides[overrideInd] or self._slots[slotInd])
	if oldSlot ~= self._selectedSlot then
		self:_selectedSlotChanged(self._selectedSlot, oldSlot)
	end
end

function Inventory._selectedSlotChanged(self: Class, newSlot: Slot.Class, oldSlot: Slot.Class)
	if self._slotConn then
		self._slotConn:Disconnect()
		self._slotConn = nil
	end

	self._slotConn = newSlot.changed:Connect(function()
		self:_updateSelectedItem()
	end)
	self:_updateSelectedItem()
end

function Inventory._updateSelectedItem(self: Class)
	local oldItem = self._selectedItem
	self._selectedItem = self._selectedSlot:GetItem()
	if oldItem ~= self._selectedItem then
		self:_selectedItemChanged(self._selectedItem, oldItem)
	end
end

function Inventory._selectedItemChanged(self: Class, newItem: Item.Class?, oldItem: Item.Class?)
	if oldItem then
		oldItem:Unequip()
	end
	if newItem then
		newItem:Equip()
	end
end

function Inventory.GetSlot(self: Class, ind: number): Slot.Class
	return self._slots[ind]
end
function Inventory.GetOverrideSlot(self: Class, ind: number): Slot.Class
	return self._overrides[ind]
end

function Inventory.GetFirstEmptySlot(self: Class): Slot.Class?
	if not self._slots[self._slotInd:Get()]:GetItem() then
		return self._slots[self._slotInd:Get()]
	end

	for i = 1, Inventory.Config.NumSlots do
		local slot = self._slots[i]
		if not slot:GetItem() then
			return slot
		end
	end

	return nil
end

function Inventory.FORCELockEmpty(self: Class, enabled: boolean?): ReplicatedLockManager.Lock
	return self._emptyForce:AddLock(enabled	, false)
end

function Inventory.LockEmpty(self: Class): ReplicatedLockManager.Lock?
	if self:GetOverrideInd() ~= -1 and not self:CanSwap() then
		return nil
	end
	return self._emptyForce:AddLock(true, true)
end

function Inventory.GetHeldSlot(self: Class): Slot.Class
	return self._selectedSlot
end

function Inventory.GetNonOverrideHeld(self: Class): Slot.Class
	return self._slots[self._slotInd:Get()]
end

function Inventory.CanNonOverrideSwap(self: Class): boolean
	local slot = self:GetNonOverrideHeld()
	local item = slot:GetItem()
	if not item then
		return true
	end

	return not item._allowSwapping:IsLocked()
end

function Inventory.SetSlot(self: Class, ind: number): boolean
	if not (self:CanSwap() or (self:IsOverride() and self:CanNonOverrideSwap())) then
		return false
	end

	self._slotInd:Set(ind)
	return self._slotInd:Get() == ind
end

function Inventory.SetOverride(self: Class, ind: number): boolean
	if ind == -1 then
		return false
	end

	if not self:CanSwap() then
		return false
	end

	self._overrideInd:Set(ind)
	return self._slotInd:Get() == ind
end

function Inventory.GetNonOverrideSlot(self: Class): Slot.Class
	return self._slots[self._slotInd:Get()]
end

function Inventory.IsOverride(self: Class): boolean
	return self:GetOverrideInd() ~= 0
end

--function Inventory.Lock(self: Class)
--	self._slotInd:SetLocked(true)
--	self._overrideInd:SetLocked(true)
--end

--function Inventory.Unlock(self: Class)
--	self._slotInd:SetLocked(false)
--	self._overrideInd:SetLocked(false)
--end

function Inventory.IsLocked(self: Class): boolean
	return self._slotInd:IsLocked()
end

function Inventory.GetPlayerInventory(plr: Player?): Class
	local player = plr or Players.LocalPlayer
	while Inventory.PreparingInventories[player] do
		Inventory.InventoryCreated:Wait()
	end
	return Inventory.Inventories[player] or Inventory.new(plr)
end

function Inventory.GetPlayerInventoryDontCreate(plr: Player?): Class?
	local player = plr or Players.LocalPlayer
	while Inventory.PreparingInventories[player] do
		Inventory.InventoryCreated:Wait()
	end
	return Inventory.Inventories[player]
end

function Inventory.GetExistingPlayerInventory(plr: Player?): Class?
	local player = plr or Players.LocalPlayer
	return Inventory.Inventories[player]
end

function Inventory.ReturnSlots(self: Class)
	self._slotInd:Set(1)
	self._overrideInd:Set(0)
end

function Inventory.DropAll(self: Class, dropPosition: CFrame?)
	if not RunService:IsServer() then
		error("Inventory DropAll can only be called on the server!")
	end

	local ServerItem = require(ServerScriptService.Classes.Core.Item)

	for ind, slot in self._slots do
		local item = (slot :: Slot.Class):GetItem() :: ServerItem.Class?
		if not item then
			continue
		end

		item:_setHolder(nil);
		--item:_handleNewHolderPlr();
		(slot :: Slot.Class):SetItem(nil)
		--item:Unequip()
		Knit.GetService("ItemService"):_slotCleared(self, ind)

		local handle = item._model.PrimaryPart or item._model:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			handle.CFrame = dropPosition or self._lastRootCF
		end

	end
end

function Inventory.Drop(self: Class, slotInd: number, dropPosition: CFrame?, direction: Vector3?)
	if not RunService:IsServer() then
		error("Inventory Drop can only be called on the server!")
	end

	local slot = self._slots[slotInd]

	if not slot then
		return
	end

	local ServerItem = require(ServerScriptService.Classes.Core.Item)

	local item = slot:GetItem() :: ServerItem.Class?
	if not item then
		return
	end

	item:_setHolder(nil)
	slot:SetItem(nil)
	Knit.GetService("ItemService"):_slotCleared(self, slotInd)

	local handle = item._model.PrimaryPart or item._model:FindFirstChild("Handle")
	local velocityDir = (if direction and direction ~= Vector3.zero then direction.Unit else Vector3.zero)
	if handle and handle:IsA("BasePart") then
		handle.CFrame = dropPosition or self._lastRootCF

		handle:SetNetworkOwner(self._player)

		if velocityDir ~= Vector3.zero then
			local ItemService = require(game.ServerScriptService.Services.ItemService) :: any
			ItemService.Client._setItemVelocity:Fire(self._player, handle, velocityDir * self.Config.ThrowSpeed)
		end
	end
end

function Inventory.GetSlotItemUUIDs(self: Class)
	local ids = {}
	for ind, slot in self._slots do
		local item = (slot :: Slot.Class):GetItem()
		if item then
			ids[ind] = item:GetUUID()
		end
	end
	return ids
end

function Inventory.Destroy(self: Class)
	if self._slotConn then
		self._slotConn:Disconnect()
		self._slotConn = nil
	end
	self._indConn:Disconnect()
	self._overrideIndConn:Disconnect()

	self._slotInd:Destroy()
	self._overrideInd:Destroy()

	self._plrConn:Disconnect()
	self._emptyConn:Disconnect()
	self._emptyForce:Destroy()

	if self._rootConn then
		self._rootConn:Disconnect()
		self._rootConn = nil
	end

	if RunService:IsServer() then
		local serverItem = require(game.ServerScriptService.Classes.Core.Item)
		self:DropAll()

		for _, overrideSlot in self._overrides do
			local item = (overrideSlot :: Slot.Class):GetItem() :: serverItem.Class?
			if not item then
				continue
			end

			item:Destroy()
		end
	end

	for _, slot in self._slots do
		(slot :: Slot.Class):Destroy()
	end

	for _, slot in self._overrides do
		(slot :: Slot.Class):Destroy()
	end
end

return Inventory