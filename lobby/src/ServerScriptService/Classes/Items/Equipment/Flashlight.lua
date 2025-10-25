--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local ServerScriptService = game:GetService('ServerScriptService')

-- CLASSES
local ParentClass = require(ServerScriptService.Classes.Items.Base.TieredItem)
local ItemClass = require(ServerScriptService.Classes.Core.Item)
local SyncedValue = require(ReplicatedStorage.Classes.Util.Net.SyncedValue)

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CONSTANTS
local Assets = ReplicatedStorage.Assets

local Flashlight = {}
Flashlight.__index = Flashlight
Flashlight.AnimationsFolder = Assets.Animations.Items.Flashlight

setmetatable(Flashlight, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	On: SyncedValue.Class<boolean>
}, Flashlight)) & ParentClass.Class
export type Item = typeof(Flashlight) & ParentClass.Item

function Flashlight.new(model: ItemClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any}): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Flashlight._init(self: Class, model: ItemClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any})	
	ParentClass._init(self, model, uuid, plr, serialized)

	self.On = SyncedValue.new(self._uuid.."_on", serialized.On or false, function(_, plr, val)
		if plr ~= self:GetHolderPlayer() then
			return false
		end

		if typeof(val) ~= "boolean" then
			return false
		end

		return true, val
	end)

	self.On.changed:Connect(function()
		if self._equipped then
			self:LoadAnimation("Click"):Play()
		end
	end)
end

function Flashlight.SerializeValues(self: Class)
	local ret = ParentClass.SerializeValues(self)
	ret.On = self.On:Get()

	return ret
end

function Flashlight.Destroy(self: Class)
	self.On:Destroy()

	ParentClass.Destroy(self)
end

function Flashlight.OnFrame(self: Class, dt: number)

end

return Flashlight