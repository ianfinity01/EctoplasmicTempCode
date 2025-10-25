--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local Item = require(ReplicatedStorage.Classes.Core.ItemBase)

local Flickerer = {}
Flickerer.__index = Flickerer

setmetatable(Flickerer, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_item: Item.Class
}, Flickerer)) & ParentClass.Class

function Flickerer.new(item: Item.Class): Class
	local self = setmetatable({}, Flickerer) :: Class
	self:_init(item)

	return self
end

function Flickerer._init(self: Class, item: Item.Class)
	ParentClass._init(self)
	
	self._item = item
end

function Flickerer.GetValue(self: Class): number
	return 1
end

function Flickerer.Destroy(self: Class)
	
end

return Flickerer