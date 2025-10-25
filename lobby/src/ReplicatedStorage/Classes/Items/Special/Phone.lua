--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local Players = game:GetService("Players")

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Items.Base.FocusItem)
local Item = require(ReplicatedStorage.Classes.Core.Item)

-- CONSTANTS
local Assets = ReplicatedStorage.Assets
local player = Players.LocalPlayer
local Gui = player.PlayerGui:WaitForChild("Phone")

-- COMPONENTS
local TransitionGradient = require(ReplicatedStorage.ClientComponents.UI.TransitionGradient)

-- CONTROLLERS
local ComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)

local Phone = {}
Phone.__index = Phone
Phone.AnimationsFolder = Assets.Animations.Items.Phone

setmetatable(Phone, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{

}, Phone)) & ParentClass.Class
export type Item = typeof(Phone) & ParentClass.Item

function Phone.new(model: Item.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any}): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Phone._init(self: Class, model: Item.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any})
	ParentClass._init(self, model, uuid, plr, serialized)
end

function Phone.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end

	ParentClass.Equip(self)
	
	if self._viewmodel and self:ImHolding() then
		Gui.Enabled = true
		Gui.Adornee = self._viewmodel:FindFirstChild("Screen")
		local transition = ComponentController:GetInstanceComponentByTag(Gui.Main.UIGradient, "TransitionGradient") :: TransitionGradient.Class
		if transition then
			transition:Set(1)
			transition:Transition(0, 2)
		end
	end
end

function Phone.Unequip(self: Class)
	if not self._equipped then
		return
	end
	
	if self._viewmodel and self._viewmodel == Gui.Adornee then
		Gui.Enabled = false
		Gui.Adornee = nil
	end

	ParentClass.Unequip(self)
end

return Phone