--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local ServerScriptService = game:GetService('ServerScriptService')

-- CLASSES
local ParentClass = require(ServerScriptService.Classes.Items.Base.Placeable)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local SyncedValue = require(ReplicatedStorage.Classes.Util.Net.SyncedValue)

-- CLASSES
local Assets = ReplicatedStorage.Assets

local Camcorder = {}
Camcorder.__index = Camcorder
Camcorder.AnimationsFolder = Assets.Animations.Items.Camcorder

setmetatable(Camcorder, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	NightVision: SyncedValue.Class<boolean>,
	_updateOpenConns: {EventEmitter.Connection},
}, Camcorder)) & ParentClass.Class
export type Item = typeof(Camcorder) & ParentClass.Item

function Camcorder.new(model: ParentClass.ItemModel, uuid: string, plr: Player?, data: {[string]: any}?): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Camcorder._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, data: {[string]: any}?)	
	self.NightVision = SyncedValue.new(uuid.."_NV", false, function(_, plr, val)
		return true, not not val
	end)

	ParentClass._init(self, model, uuid, plr, data)

	self._updateOpenConns = {
		self._holderPlr.changed:Connect(function()
			self:UpdateOpen()
		end),
		self._placed.changed:Connect(function()
			self:UpdateOpen()
		end)
	}

	self:UpdateOpen()
end

function Camcorder.UpdateOpen(self: Class)
	local open = self._holderPlr:Get() or self._placed:Get()

	local door = (self._model :: any).Door
	door.Joint.C0 = open and door.Open.C0 or door.Closed.C0
	door.Joint.C1 = open and door.Open.C1 or door.Closed.C1
end

function Camcorder.SerializeValues(self: Class)
	local ret = ParentClass.SerializeValues(self)
	ret.NV = self.NightVision:Get()

	return ret
end

function Camcorder.Destroy(self: Class)
	self.NightVision:Destroy()

	ParentClass.Destroy(self)

	for _, conn in self._updateOpenConns do
		(conn :: EventEmitter.Connection):Disconnect()
	end
	table.clear(self._updateOpenConns)
end

return Camcorder