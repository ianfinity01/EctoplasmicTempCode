--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local HTTPService = game:GetService("HttpService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local ItemManager = require(ReplicatedStorage.Modules.ItemManager)

-- CONSTANTS
local Assets = ReplicatedStorage.Assets

-- CLASSES
local Inventory = require(ReplicatedStorage.Classes.Core.Inventory)
local Cup = require(ServerScriptService.Classes.Items.Misc.Cup)

-- KNIT SERVICES
local ItemService = require(ServerScriptService.Services.ItemService)

local CupSource = {}
CupSource.__index = CupSource

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(CupSource, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{

}, CupSource)) & ParentComponent.Class
export type Component = typeof(CupSource) & ParentComponent.Component

function CupSource.new(instance: Instance) : Class
	local self = setmetatable({}, CupSource) :: Class
	self:_init(instance)

	return self
end

function CupSource._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
	
	
end

function CupSource.ClientSignal(self: Class, plr: Player)
	local inv = Inventory.GetExistingPlayerInventory(plr)
	if not inv then
		return
	end
	
	if not inv:GetFirstEmptySlot() then
		return
	end
	
	local model = Assets.Models.ItemModels.Cup:Clone()
	model.Parent = game.Workspace.GroundItems
	
	local cup = ItemManager:CreateItem("Cup", model) :: Cup.Class
	
	local success = ItemService:GiveInventoryItem(inv, cup)
	
	if not success then
		cup:Destroy()
		model:Destroy()
	end
end

function CupSource.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return CupSource :: Component