--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil = require(ReplicatedStorage.Enums.Util)

-- CONTROLLERS
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)

-- CLASSES
local KeyBind = require(ReplicatedStorage.Classes.Core.KeyBind)

-- CONSTANTS
local player = Players.LocalPlayer

-- INITIALIZATION


-- CONTROLLER DEF
local KeyBindController = {
	Name = "KeyBindController",
	Binds = {} :: {[Enums.KeyBind]: KeyBind.Class}
}

-- TYPE DEF
export type Controller = typeof(KeyBindController)

function KeyBindController.KnitStart(self: Controller)
	
end

function KeyBindController.GetKeybind(self: Controller, bind: Enums.KeyBind)
	local playerSettings = SettingsController:GetSettings()
	
	if self.Binds[bind] then
		return self.Binds[bind]
	end
	
	local rawBindData = playerSettings:Get(Enums.SettingsKey.KeyBinds)[bind]
	local bindData = {}
	
	for _, bind in rawBindData do
		if typeof(bind) == "string" then
			table.insert(bindData, KeyBind.Key.new(Enum.KeyCode[bind]))
		else
			table.insert(bindData, KeyBind.Key.new(bind))
		end
	end
	
	local keyBind = KeyBind.new(EnumUtil.GetItemName(Enums.KeyBind, bind), bindData)
	self.Binds[bind] = keyBind
	return keyBind
end

return KeyBindController