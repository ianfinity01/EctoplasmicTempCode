--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.Item)
local Remote = require(ReplicatedStorage.Classes.Util.Net.Remote)
local Sequence = require(ReplicatedStorage.Classes.Util.Sequence)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Inventory = require(ReplicatedStorage.Classes.Core.Inventory)
local ReplicatedValue = require(ReplicatedStorage.Classes.Util.Net.ReplicatedValue)
local LockManager = require(ReplicatedStorage.Classes.Util.LockManager)
local LockManagerLite = require(ReplicatedStorage.Classes.Util.LockManagerLite)

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- COMPONENTS
local SpellRing = require(ReplicatedStorage.ClientComponents.VFX.SpellRing)

-- CONTROLLERS
local ComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)
local CameraController = require(ReplicatedStorage.Controllers.CameraController)

-- CONSTANTS
local Assets = ReplicatedStorage.Assets

local Item = {}
Item.__index = Item
Item.AnimationsFolder = Assets.Animations.Items.PacifySpell

setmetatable(Item, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_handSpellRings: {SpellRing.Class},
	_model: ParentClass.ItemModel & {
		Left: Model
	},
	_viewmodelSpellRings: {SpellRing.Class},
	_serverFinished: ReplicatedValue.Class<boolean>,
	_endConn: RBXScriptConnection,
	_endConn2: RBXScriptConnection,
	_swapLock: LockManager.Lock?,
	_camLock: LockManagerLite.Lock?
}, Item)) & ParentClass.Class
export type Item = typeof(Item) & ParentClass.Item

function Item.new(model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any}): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Item._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any})
	ParentClass._init(self, model, uuid, plr, serialized)
	
	self._serverFinished = ReplicatedValue.new(uuid.."_serverFinish", not not serialized.serverFinished, false)
	self._handSpellRings = {
		ComponentController:GetInstanceComponentByTag(self._model.Left, "SpellRing") :: SpellRing.Class,
		ComponentController:GetInstanceComponentByTag(self._model, "SpellRing") :: SpellRing.Class
	}
	
	self:ConnectServerAnimPlay(self.AnimationsFolder.Third.Equip.AnimationId, function(track)
		local c1 = track:GetMarkerReachedSignal("Show"):Once(function(param)
			local len = tonumber(param) or 0
			for _, ring in self._handSpellRings do
				(ring :: SpellRing.Class):DoIntro(len)
			end
		end)
		local c2 = track:GetMarkerReachedSignal("Effect"):Once(function(param)
			local len = tonumber(param) or 0
			for _, ring in self._handSpellRings do
				(ring :: SpellRing.Class):Hide()
			end
		end)
		
		track.Stopped:Once(function()
			c1:Disconnect()
			c2:Disconnect()
		end)
	end)
	
	for _, ring in self._handSpellRings do
		(ring :: SpellRing.Class):Hide()
	end
end

function Item.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end
	

	ParentClass.Equip(self)
	
	
	if self:ImHolding() then
		
		if self._equipAnim and self._equipAnim.IsPlaying then
			self._swapLock = self:LockSwapping()
			for _, ring in self._viewmodelSpellRings do
				(ring :: SpellRing.Class):Hide()
			end
			
			self._camLock = CameraController.MainCamera.animLocker:AddLock()

			self._equipAnim:GetMarkerReachedSignal("Show"):Connect(function(param)
				local len = tonumber(param) or 0
				for _, ring in self._viewmodelSpellRings do
					(ring :: SpellRing.Class):DoIntro(len)
				end
			end)
			self._equipAnim:GetMarkerReachedSignal("Effect"):Connect(function(param)
				local len = tonumber(param) or 0
				for _, ring in self._viewmodelSpellRings do
					(ring :: SpellRing.Class):Hide()
				end
			end)
			
			local clientFinished = false
			self._endConn = self._equipAnim.Stopped:Connect(function()
				clientFinished = true
				if self._serverFinished:Get() then
					self:End()
				end
			end)
			self._endConn2 = self._serverFinished.changed:Connect(function()
				if not self._serverFinished:Get()  then
					return
				end
				if clientFinished then
					self:End()
				end
			end)
		else			
			self:End()
		end
	end
end

function Item.End(self: Class)
	if self._camLock then
		self._camLock:Remove()
		self._camLock = nil
	end
	if self._swapLock then
		self._swapLock:Remove()
		self._swapLock = nil
	end
	local inventory = Inventory.GetExistingPlayerInventory(Players.LocalPlayer)
	if inventory then
		inventory:SetOverride(0)
	end
end

function Item.OnFrame(self: Class, dt: number)
	ParentClass.OnFrame(self, dt)
end

function Item._createViewmodel(self: Class)
	local viewmodel = ParentClass._createViewmodel(self)
	
	
	self._viewmodelSpellRings = {
		ComponentController:GetInstanceComponentByTag((viewmodel :: any).Left, "SpellRing") :: SpellRing.Class,
		ComponentController:GetInstanceComponentByTag((viewmodel :: any), "SpellRing") :: SpellRing.Class
	}
	
	return viewmodel
end

function Item.SerializeValues(self: Class)
	local ret = ParentClass.SerializeValues(self)
	ret.serverFinished = self._serverFinished:Get()
	
	return ret
end

function Item._clearViewmodel(self: Class)
	ParentClass._clearViewmodel(self)
	
	self._viewmodelSpellRings = {}
end

function Item.Unequip(self: Class)
	if not self._equipped then
		return
	end
	
	self._endConn:Disconnect()
	self._endConn2:Disconnect()
	
	if self._camLock then
		self._camLock:Remove()
		self._camLock = nil
	end
	if self._swapLock then
		self._swapLock:Remove()
		self._swapLock = nil
	end

	ParentClass.Unequip(self)
end

function Item.Destroy(self: Class)
	ParentClass.Destroy(self)
	
	self._serverFinished:Destroy()
end

return Item