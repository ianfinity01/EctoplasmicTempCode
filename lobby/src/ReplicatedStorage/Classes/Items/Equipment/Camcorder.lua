--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Items.Base.Placeable)
local SyncedValue = require(ReplicatedStorage.Classes.Util.Net.SyncedValue)

-- CLASSES
local Assets = ReplicatedStorage.Assets
local Flickerer = require(ReplicatedStorage.Classes.Util.Flickerer)

local Camcorder = {}
Camcorder.__index = Camcorder
Camcorder.AnimationsFolder = Assets.Animations.Items.Camcorder
Camcorder.Camcorders = {} :: {Class}

setmetatable(Camcorder, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	NightVision: SyncedValue.Class<boolean>,
	_flickerer: Flickerer.Class
}, Camcorder)) & ParentClass.Class
export type Item = typeof(Camcorder) & ParentClass.Item

function Camcorder.new(model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any}): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Camcorder._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any})
	if serialized.NV == nil then
		error("NV was not specified in creation of Camcorder!")
	end
	
	self.NightVision = SyncedValue.new(uuid.."_NV", serialized.NV, function(_, plr, val)
		return true, not not val
	end)
	self._flickerer = Flickerer.new(self)
	
	ParentClass._init(self, model, uuid, plr, serialized)
	
	table.insert(Camcorder.Camcorders, self)
end

function Camcorder.GetConnectionCF(self: Class): CFrame?
	if (self._holderPlr:Get() and self._holder) or self._placed:Get() then
		return (self._model :: any).Lens.CFrame
	end
	
	return nil
end

function Camcorder.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end
	
	ParentClass.Equip(self)
end

function Camcorder.GetClarity(self: Class)
	return self._flickerer:GetValue()
end

function Camcorder.Unequip(self: Class)
	if not self._equipped then
		return
	end
	
	ParentClass.Unequip(self)
end

function Camcorder.SerializeValues(self: Class)
	local ret = ParentClass.SerializeValues(self)
	ret.NV = self.NightVision:Get()
	
	return ret
end

function Camcorder.Destroy(self: Class)
	self.NightVision:Destroy()
	
	ParentClass.Destroy(self)
	
	local ind = table.find(Camcorder.Camcorders, self)
	if ind then
		table.remove(Camcorder.Camcorders, ind)
	end
end

return Camcorder