--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local ServerScriptService = game:GetService('ServerScriptService')

-- CLASSES
local ParentClass = require(ServerScriptService.Classes.Core.Item)
local Remote = require(ReplicatedStorage.Classes.Util.Net.Remote)
local Sequence = require(ReplicatedStorage.Classes.Util.Sequence)

-- CLASSES
local Assets = ReplicatedStorage.Assets

local Item = {}
Item.__index = Item
Item.AnimationsFolder = Assets.Animations.Items.DoorSealSpell

setmetatable(Item, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
}, Item)) & ParentClass.Class
export type Item = typeof(Item) & ParentClass.Item

function Item.new(model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any}): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Item._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any})
	ParentClass._init(self, model, uuid, plr, serialized)
	
	local castCtx = self:CreateActionContext("cast",
		function(plr)

			return Sequence.new({
				{
					Exec = function()
						local anim = self:LoadAnimation("Use")
						anim:Play()
						anim.Stopped:Wait()
					end,
					Cancel = function()

					end,
				}
			}), function(canceled)

			end
		end,
		true
	)
end

function Item.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end

	ParentClass.Equip(self)
end

function Item.Unequip(self: Class)
	if not self._equipped then
		return
	end

	ParentClass.Unequip(self)
end

function Item.Destroy(self: Class)
	ParentClass.Destroy(self)
end

return Item