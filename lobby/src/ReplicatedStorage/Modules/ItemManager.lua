--!strict
-- SERVICES
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HTTPService = game:GetService("HttpService")

-- CONSTANTS
local Assets = ReplicatedStorage.Assets
local ItemsFolder: Folder
local ItemMod: ModuleScript
if RunService:IsServer() then
	ItemsFolder = game:GetService("ServerScriptService").Classes.Items
	ItemMod = game:GetService("ServerScriptService").Classes.Core.Item
else
	ItemsFolder = ReplicatedStorage.Classes.Items
	ItemMod = ReplicatedStorage.Classes.Core.Item
end

-- CLASSES
local ItemBase = require(ReplicatedStorage.Classes.Core.ItemBase)
local Item = require(ItemMod) :: ItemBase.Class
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

local manager = {}
manager.Items = {} :: {[string]: ItemBase.Class}
manager.ModelItems = {} :: {[ItemBase.ItemModel]: ItemBase.Class}
manager.ItemCreated = EventEmitter.new()
manager.ItemDestroyed = EventEmitter.new()

export type Module = typeof(manager) & {
	
}

--[[
Creates a new item and registers it
<code>className: string</code> The name of the class of item you are creating (eg: "Cup")
<code>model: ItemBase.ItemModel?</code> The model of the item you are creating, must have a parent
<code>uuid: string?</code> A unique uuid that should be the same between client and server for proper replication. Leave as nil to generate
<code>holderPlr: Player?</code> The player that is holding it
<code>serialization: {[string]: any}</code> The serialization of the item's state as typically provided by the server
]]
function manager.CreateItem(self: Module, className: string, model: ItemBase.ItemModel, uuid: string?, holderPlr: Player?, serialization: {[string]: any}?)
	local classMod = ItemsFolder:FindFirstChild(className, true)
	if not classMod or not classMod:IsA("ModuleScript") then
		--error(`Invalid class name '{className}'`)
		classMod = ItemMod
	end
	
	if not model.Parent then
		error("Attempt to create an item from a destroyed model!")
	end
	
	if uuid and self.Items[uuid] then
		error(`Failed to create item, uuid '{uuid}' already in use!`)
	end
	
	local class = require(classMod) :: ItemBase.ItemBase
	local item = setmetatable({}, class) :: ItemBase.Class
	
	local s, e = pcall(function()
		item:_init(model, uuid or HTTPService:GenerateGUID(false), holderPlr, serialization or {})
	end)
	
	if not s then
		local s2, e2 = pcall(function()
			item:Destroy()
		end)
		
		if not s2 then
			warn("Error while cleaning up item after failed creation:\n"..e2)
		end
		
		error	("Error in creation of an item:\n"..e)
	end
	
	self.Items[item:GetUUID()] = item
	self.ModelItems[item:GetModel()] = item
	
	self.ItemCreated:Fire(item)
	
	return item
end

function manager.GetItemByModel(self: Module, model: ItemBase.ItemModel): ItemBase.Class?
	return self.ModelItems[model]
end

function manager.GetItemByModelWait(self: Module, model: ItemBase.ItemModel): ItemBase.Class
	while not self.ModelItems[model] do
		self.ItemCreated:Wait()
	end
	return self.ModelItems[model]
end

function manager.GetItemByUUID(self: Module, uuid: string): ItemBase.Class?
	return self.Items[uuid]
end

function manager.GetItemByUUIDWait(self: Module, uuid: string): ItemBase.Class
	while not self.Items[uuid] do
		self.ItemCreated:Wait()
	end
	return self.Items[uuid]
end


function manager.GetItemData(self: Module, item: ItemBase.Class): (string, ItemBase.ItemModel, string, Player?, {[string]: any})
	local className = item:GetModel().Name
	local model = item:GetModel()
	local uuid = item:GetUUID()
	local holder = item:GetHolderPlayer()
	local values = item:SerializeValues()
	return className, model, uuid, holder, values
end

function manager.SerializeAll(self: Module)
	local items = {}
	for _, item in self.Items do
		table.insert(items, {self:GetItemData(item :: ItemBase.Class)})
	end
	return items
end

ItemBase.ItemDestroyed:Connect(function(item)
	local uuid = item:GetUUID()
	if not manager.Items[uuid] then
		return
	end
	
	manager.Items[uuid] = nil
	manager.ModelItems[item:GetModel()] = nil
	manager.ItemDestroyed:Fire(item)
end)

return manager :: Module