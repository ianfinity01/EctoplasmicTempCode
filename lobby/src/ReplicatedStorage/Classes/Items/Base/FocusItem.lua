--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.Item)
local FocusItemCamera = require(ReplicatedStorage.Classes.Cameras.FocusItemCamera)
local Inventory = require(ReplicatedStorage.Classes.Core.Inventory)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONTROLLERS
local CameraController = require(ReplicatedStorage.Controllers.CameraController)
local KeybindController = require(ReplicatedStorage.Controllers.KeyBindController)

-- CONSTANTS
local Assets = ReplicatedStorage.Assets
local ViewmodelAsset = Assets.Models.Viewmodel

local FocusItem = {}
FocusItem.__index = FocusItem

setmetatable(FocusItem, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_focusCam: FocusItemCamera.Class?,
	_camChangeConn: EventEmitter.Connection?,
	_cancelConns: {EventEmitter.Connection}
}, FocusItem)) & ParentClass.Class
export type Item = typeof(FocusItem) & ParentClass.Item

function FocusItem.new(): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function FocusItem._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, values: {[string]: any})
	self._cancelConns = {}
	
	ParentClass._init(self, model, uuid, plr, values)
end

function FocusItem.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end
	
	ParentClass.Equip(self)
	
	
	if self:ImHolding() then
		local cancelBinds = {
			KeybindController:GetKeybind(Enums.KeyBind.MoveForward),
			KeybindController:GetKeybind(Enums.KeyBind.MoveBackward),
			KeybindController:GetKeybind(Enums.KeyBind.MoveLeft),
			KeybindController:GetKeybind(Enums.KeyBind.MoveRight)
		}
		
		for _, bind in cancelBinds do
			table.insert(self._cancelConns, bind.pressed:Connect(function()
				local inv = Inventory.GetPlayerInventory()
				inv:SetOverride(0)
			end))
		end
			
		local focusCam = FocusItemCamera.new(ViewmodelAsset["Right Arm"].Size.Y)
		self._focusCam = focusCam
		if CameraController.CurrentCamera == CameraController.MainCamera then
			CameraController:SetCamera(focusCam)
		end
		self._camChangeConn = CameraController.CurrentCameraChanged:Connect(function(newCam)
			if CameraController.CurrentCamera == CameraController.MainCamera then
				CameraController:SetCamera(focusCam)
			end
		end)
	end
end

function FocusItem.Unequip(self: Class)
	if not self._equipped then
		return
	end
	
	ParentClass.Unequip(self)
	
	if self._camChangeConn then
		self._camChangeConn:Disconnect()
		self._camChangeConn = nil
	end
	
	if self._focusCam then
		if CameraController.CurrentCamera == self._focusCam then
			CameraController:SetCamera(CameraController.MainCamera)
		end
		self._focusCam:Destroy()
		self._focusCam = nil
	end
	
	for i = #self._cancelConns, 1, -1 do
		local conn = self._cancelConns[i]
		conn:Disconnect()
		table.remove(self._cancelConns, i)
	end
end

return FocusItem