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

local CupSink = {}
CupSink.__index = CupSink

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(CupSink, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{

}, CupSink)) & ParentComponent.Class
export type Component = typeof(CupSink) & ParentComponent.Component

function CupSink.new(instance: Instance) : Class
	local self = setmetatable({}, CupSink) :: Class
	self:_init(instance)

	return self
end

function CupSink._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
	
	
end

function CupSink.ClientSignal(self: Class, plr: Player)
	local inv = Inventory.GetExistingPlayerInventory(plr)
	if not inv then
		return
	end
	
	local heldItem = inv:GetHeldSlot():GetItem()
	if not heldItem or not heldItem:IsA(Cup) then
		return
	end
	
	inv:Drop(inv:GetHeldSlot():GetIndex())
	
	heldItem:Destroy()
	heldItem:GetModel():Destroy()
end

function CupSink.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return CupSink :: Component