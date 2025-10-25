--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local Loadout = require(ReplicatedStorage.Classes.Data.EquipmentLoadout)

return Loadout.new({
	["Flashlight"] = "Old",
	["EMF Reader"] = "Old",
	["Thermometer"] = "Old",
	["Geiger Counter"] = "Old",
	["UV Goggles"] = "Old",
	["Cursed Mirror"] = "Regular",
	["Camcorder"] = "Old",
	["Spirit Box"] = "Old",
	["Writing Book"] = "Regular"
})
