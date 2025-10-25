--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local ServerScriptService = game:GetService('ServerScriptService')

-- CLASSES
local ParentClass = require(ServerScriptService.Classes.Core.Item)
local Remote = require(ReplicatedStorage.Classes.Util.Net.Remote)
local Sequence = require(ReplicatedStorage.Classes.Util.Sequence)
local ReplicatedValue = require(ReplicatedStorage.Classes.Util.Net.ReplicatedValue)

-- CLASSES
local Assets = ReplicatedStorage.Assets

local Item = {}
Item.__index = Item
Item.AnimationsFolder = Assets.Animations.Items.PacifySpell

setmetatable(Item, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_finished: ReplicatedValue.Class<boolean>	
}, Item)) & ParentClass.Class
export type Item = typeof(Item) & ParentClass.Item

function Item.new(model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any}): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Item._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any})
	ParentClass._init(self, model, uuid, plr, serialized)
	
	self._finished = ReplicatedValue.new(uuid.."_serverFinish", true)
end

function Item.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end
	
	self._finished:Set(false)

	ParentClass.Equip(self)
	
	if self._equipAnim and self._equipAnim.IsPlaying then
		self._equipAnim.Stopped:Connect(function()
			self._finished:Set(true)
		end)
		
	else
		self._finished:Set(true)
	end
end

function Item.Unequip(self: Class)
	if not self._equipped then
		return
	end
	
	self._finished:Set(true)

	ParentClass.Unequip(self)
end

function Item.SerializeValues(self: Class)
	local ret = ParentClass.SerializeValues(self)
	ret.serverFinished = self._finished:Get()

	return ret
end

function Item.Destroy(self: Class)
	ParentClass.Destroy(self)
	
	self._finished:Destroy()
end

return Item