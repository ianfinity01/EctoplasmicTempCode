--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local HTTPService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CONSTANTS
local Assets = ReplicatedStorage.Assets

-- CLASSES
local Inventory = require(ReplicatedStorage.Classes.Core.Inventory)
local Cup = require(ServerScriptService.Classes.Items.Misc.Cup)
local LockManager = require(ReplicatedStorage.Classes.Util.LockManagerLite)

-- KNIT SERVICES
local ItemService = require(ServerScriptService.Services.ItemService)

local CoffeeSource = {}
CoffeeSource.__index = CoffeeSource

CoffeeSource.Config = {
	UseTime = 3
}

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(CoffeeSource, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	instance: Instance & {
		CoffeePos: Attachment
	},
	_useTime: number,
	_frameConn: RBXScriptConnection,
	_inUseCup: Cup.Class?,
	_lastUsedCup: Cup.Class?,
	_noPickup: LockManager.Lock?
}, CoffeeSource)) & ParentComponent.Class
export type Component = typeof(CoffeeSource) & ParentComponent.Component

function CoffeeSource.new(instance: Instance) : Class
	local self = setmetatable({}, CoffeeSource) :: Class
	self:_init(instance)

	return self
end

function CoffeeSource._init(self: Class, instance: Instance)
	if not instance:FindFirstChild("CoffeePos") then
		error("No 'CoffeePos' attachment in coffee source")
	end
	
	ParentComponent._init(self, instance)
	
	self._useTime = 0
	self._frameConn = RunService.Heartbeat:Connect(function(dt)
		if not self._inUseCup then
			return
		end
		self._useTime -= dt
		
		if self._useTime <= 0 then
			self._useTime = 0
			
			if self._noPickup then
				self._noPickup:Remove()
				self._noPickup = nil
			end
			
			self._inUseCup:Fill()
			self._lastUsedCup = self._inUseCup
			self._inUseCup = nil
		end
	end)
end

function CoffeeSource.ClientSignal(self: Class, plr: Player)
	local inv = Inventory.GetExistingPlayerInventory(plr)
	if not inv then
		return
	end
	
	local heldSlot = inv:GetHeldSlot()
	local item = heldSlot:GetItem()

	if not item or not item:IsA(Cup) then
		return
	end
	
	if self._inUseCup then
		return
	end
	
	if self._lastUsedCup and self._lastUsedCup:GetPrimaryPart().Parent and self._lastUsedCup:GetPrimaryPart().CFrame == self.instance.CoffeePos.WorldCFrame then
		return
	end
	
	local cup = item :: Cup.Class
	
	if cup:IsFull() then
		return
	end
	
	inv:Drop(heldSlot:GetIndex(), self.instance.CoffeePos.WorldCFrame)
	cup:GetPrimaryPart().Anchored = true
	
	self._inUseCup = cup
	self._useTime = self.Config.UseTime
	self._noPickup = cup:LockPickup()
end

function CoffeeSource.Destroy(self: Class)
	self._frameConn:Disconnect()
	if self._noPickup then
		self._noPickup:Remove()
	end
	ParentComponent.Destroy(self)
end

return CoffeeSource :: Component