--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local ServerScriptService = game:GetService('ServerScriptService')

-- CLASSES
local ParentClass = require(ServerScriptService.Classes.Core.Item)

-- CLASSES
local Assets = ReplicatedStorage.Assets

local Phone = {}
Phone.__index = Phone
Phone.AnimationsFolder = Assets.Animations.Items.CameraFeed

setmetatable(Phone, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{

}, Phone)) & ParentClass.Class
export type Item = typeof(Phone) & ParentClass.Item

function Phone.new(model: ParentClass.ItemModel, uuid: string, plr: Player?, data: {[string]: any}?): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Phone._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, data: {[string]: any}?)
	ParentClass._init(self, model, uuid, plr, data)
end

return Phone