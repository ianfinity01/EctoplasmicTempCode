--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local ServerScriptService = game:GetService('ServerScriptService')

-- CLASSES
local ParentClass = require(ServerScriptService.Classes.Core.Item)

-- CLASSES
local Assets = ReplicatedStorage.Assets

local Empty = {}
Empty.__index = Empty
Empty.AnimationsFolder = Assets.Animations.Items.Empty

setmetatable(Empty, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{

}, Empty)) & ParentClass.Class
export type Item = typeof(Empty) & ParentClass.Item

function Empty.new(model: ParentClass.ItemModel, uuid: string, plr: Player?, data: {[string]: any}?): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Empty._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, data: {[string]: any}?)
	ParentClass._init(self, model, uuid, plr, data)
end

return Empty