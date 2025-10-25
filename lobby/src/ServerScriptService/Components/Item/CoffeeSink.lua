--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local HTTPService = game:GetService("HttpService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CONSTANTS
local Assets = ReplicatedStorage.Assets

-- CLASSES
local Inventory = require(ReplicatedStorage.Classes.Core.Inventory)
local Cup = require(ServerScriptService.Classes.Items.Misc.Cup)

-- KNIT SERVICES
local ItemService = require(ServerScriptService.Services.ItemService)

local CoffeeSink = {}
CoffeeSink.__index = CoffeeSink

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(CoffeeSink, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{

}, CoffeeSink)) & ParentComponent.Class
export type Component = typeof(CoffeeSink) & ParentComponent.Component

function CoffeeSink.new(instance: Instance) : Class
	local self = setmetatable({}, CoffeeSink) :: Class
	self:_init(instance)

	return self
end

function CoffeeSink._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
	
	
end

function CoffeeSink.ClientSignal(self: Class, plr: Player)
	local inv = Inventory.GetExistingPlayerInventory(plr)
	if not inv then
		return
	end
	
	local heldItem = inv:GetHeldSlot():GetItem() :: Cup.Class?
	if not heldItem or not heldItem:IsA(Cup) then
		return
	end
	
	heldItem:Empty()
end

function CoffeeSink.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return CoffeeSink :: Component