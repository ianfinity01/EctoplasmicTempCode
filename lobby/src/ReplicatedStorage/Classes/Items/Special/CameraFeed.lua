--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local Players = game:GetService("Players")

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.Item)
local Item = require(ReplicatedStorage.Classes.Core.Item)
local Inventory = require(ReplicatedStorage.Classes.Core.Inventory)
local Camera = require(ReplicatedStorage.Classes.Cameras.CameraFeedCamera)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local LockManager = require(ReplicatedStorage.Classes.Util.LockManager)

-- CONTROLLERS
local CameraController = require(ReplicatedStorage.Controllers.CameraController)
local KeyBindController = require(ReplicatedStorage.Controllers.KeyBindController)

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CONSTANTS
local Assets = ReplicatedStorage.Assets
local player = Players.LocalPlayer

local Phone = {}
Phone.__index = Phone
Phone.AnimationsFolder = Assets.Animations.Items.CameraFeed

setmetatable(Phone, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_introConn: RBXScriptConnection?,
	_open: boolean,
	_camera: Camera.Class?,
	_outroConn: RBXScriptConnection?,
	_destroyConn: EventEmitter.Connection?,
	_swapLock: LockManager.Lock?
}, Phone)) & ParentClass.Class
export type Item = typeof(Phone) & ParentClass.Item

function Phone.new(model: Item.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any}): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Phone._init(self: Class, model: Item.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any})
	ParentClass._init(self, model, uuid, plr, serialized)
	self._open = false
end

function Phone.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end

	ParentClass.Equip(self)
	
	if self:ImHolding() and self._equipAnim then
		local cam = Camera.new()
		self._camera = cam
		local conn = cam.onDestroy:Once(function()
			if self._camera ~= cam then
				return
			end
			
			self._camera = nil
			self:PutDown()
		end)
		self._destroyConn = conn
		CameraController:SetCamera(cam)
		self._swapLock = self:LockSwapping()
		
		self._introConn = self._equipAnim:GetMarkerReachedSignal("BeginFade"):Once(function(duration)
			duration = tonumber(duration)
			if self._camera and duration then
				self._camera:FadeIn(duration)
			end
		end)
	end
end

function Phone.OnFrame(self: Class, dt: number)
	ParentClass.OnFrame(self, dt)
	
	if not self._camera or self._camera:IsInIntro() then
		return
	end
	
	local cancelBinds = {
		KeyBindController:GetKeybind(Enums.KeyBind.MoveForward),
		KeyBindController:GetKeybind(Enums.KeyBind.MoveBackward),
		KeyBindController:GetKeybind(Enums.KeyBind.MoveLeft),
		KeyBindController:GetKeybind(Enums.KeyBind.MoveRight)
	}

	for _, bind in cancelBinds do
		if bind:IsDown() then
			self:PutDown()
			break
		end
	end
end

function Phone.PutDown(self: Class)
	if self._destroyConn then
		self._destroyConn:Disconnect()
		self._destroyConn = nil
	end
	if self._camera then
		self._camera:Destroy()
		self._camera = nil
	end
	
	local equip = self:LoadAnimation("Equip")
	equip:Play(0, 1, -1.5)
	
	self._outroConn = equip:GetMarkerReachedSignal("AlmostBeginning"):Once(function()
		local myInv = Inventory.GetPlayerInventory()
		if self._swapLock then
			self._swapLock:Remove()
			self._swapLock = nil
		end
		myInv:SetOverride(0)
	end)
end

function Phone.Unequip(self: Class)
	if not self._equipped then
		return
	end
	
	if self._destroyConn then
		self._destroyConn:Disconnect()
		self._destroyConn = nil
	end
	
	if self._camera then
		self._camera:Destroy()
		self._camera = nil
	end
	
	if self._outroConn then
		self._outroConn:Disconnect()
		self._outroConn = nil
	end
	
	if self._swapLock then
		self._swapLock:Remove()
		self._swapLock = nil
	end
	
	if self._introConn then
		self._introConn:Disconnect()
		self._introConn = nil
	end

	ParentClass.Unequip(self)
end

return Phone