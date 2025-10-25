--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HTTPService = game:GetService("HttpService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local Util = require(ReplicatedStorage.Enums.Util)
local RawDefaultKeys = require(ReplicatedStorage.Data.DefaultKeybinds)
local DefaultFiles = require(ReplicatedStorage.Data.DefaultFiles)
local MiscData = require(ReplicatedStorage.Data.Misc)
local Equipment = require(ReplicatedStorage.Data.Equipment)
local LoadoutSlots = require(ReplicatedStorage.Data.LoadoutSlots)

-- CLASSES
local EquipmentLoadout = require(ReplicatedStorage.Classes.Data.EquipmentLoadout)

-- INITIALIZATION
local DefaultKeys = {} :: {[Enums.KeyBind]: {string | number}}
for bind, keys in RawDefaultKeys do
	local newKeys = {} :: {string | number}
	for _, key in keys do
		if typeof(key) == "EnumItem" then
			table.insert(newKeys, key.Name)
		else 
			table.insert(newKeys, key)
		end
	end
	DefaultKeys[bind] = newKeys
end

function enumCheck(val: any, enum: Enums.Enum | string): boolean
	return val and Util.IsValid(enum, val)
end

function typeCheck(val: any, typ: string): boolean
	return typeof(val) == typ
end

function numberRangeCheck(val: any, min: number, max: number): boolean
	return typeof(val) == "number" and val >= min and val <= max
end

return {
	[Enums.SettingsKey.ComputerWallpaper] = {
		Check = function(val)
			if typeof(val) ~= "string" then
				return nil
			end
			return val
		end,
	},
	[Enums.SettingsKey.CameraSmoothing] = {
		Check = function(val)
			return typeCheck(val, "number") and val or 1
		end,
	},
	[Enums.SettingsKey.CameraSensitivity] = {
		Check = function(val)
			return typeCheck(val, "number") and val or 1
		end,
	},
	[Enums.SettingsKey.TurnDirectionalTiltStrength] = {
		Check = function(val)
			return typeCheck(val, "number") and val or 1
		end,
	},
	[Enums.SettingsKey.MoveDirectionalTiltStrength] = {
		Check = function(val)
			return typeCheck(val, "number") and val or 1
		end,
	},
	[Enums.SettingsKey.CameraBobbingStrength] = {
		Check = function(val)
			return typeCheck(val, "number") and val or 1
		end,
	},
	[Enums.SettingsKey.ToggleCrouch] = {
		Check = function(val)
			return not not val
		end,
	},
	[Enums.SettingsKey.KeyBinds] = {
		Check = function(val)
			if not val or not typeCheck(val, "table") then
				return DefaultKeys
			end
			
			local ret = {}
			for bind, keys in val do
				if not DefaultKeys[bind] or typeof(keys) ~= "table" then
					continue
				end
				
				local validKeys = true
				for _, key in keys do
					if typeof(key) == "string" then
						local s = pcall(function()
							local e = Enum.KeyCode[key]
						end)
						if not s then
							validKeys = false
							break
						end
					elseif typeof(key) == "number" then
						local valid = Util.IsValid(Enums.Key, key)
						if not valid then
							validKeys = false
							break
						end
					else
						validKeys = false
						break
					end
				end
				
				if not validKeys then
					continue
				end
				
				ret[bind] = keys
			end
			
			for bind, keys in DefaultKeys do
				if not ret[bind] then
					ret[bind] = keys
				end
			end
			
			return ret
		end,
	},
	[Enums.SettingsKey.LaptopFiles] = {
		Check = function(val: string)
			if not val or not typeCheck(val, "string") then
				return HTTPService:JSONEncode(DefaultFiles)
			end
			if val:len() > MiscData.LaptopDiskSize * 2 then
				return HTTPService:JSONEncode(DefaultFiles)
			end
			
			return val
		end,
	},
	[Enums.SettingsKey.InstalledApps] = {
		Check = function(val: {string}?): {}?
			if not val then
				return val
			end
			
			if not typeCheck(val, "table") then
				return nil
			end
			
			for ind = #val, 1, -1 do
				local app = (val :: {string})[ind]
				if ReplicatedStorage:FindFirstChild("LaptopCode") and not ReplicatedStorage.LaptopCode.Applications:FindFirstChild(app) then
					table.remove(val, ind)
				end
			end
			
			return val
		end,
	},
	[Enums.SettingsKey.RegisteredApps] = {
		Check = function(val: {string})
			if not val then
				return {}
			end
			
			if not typeCheck(val, "table") then
				return {}
			end
			
			for ind = #val, 1, -1 do
				local app: string = (val :: {string})[ind]
				if not ReplicatedStorage.LaptopCode.Applications:FindFirstChild(app) then
					table.remove(val, ind)
				end
			end
			
			return val
		end,
	},
	[Enums.SettingsKey.ComputerClock] = {
		Check = function(val)
			if val == nil then
				return true
			end
			return not not val
		end,
	},
	[Enums.SettingsKey.ComputerWatermark] = {
		Check = function(val)
			if val == nil then
				return true
			end
			return not not val
		end,
	},
	[Enums.SettingsKey.LastInvites] = {
		Check = function(val)
			if typeof(val) ~= "table" then
				return {}
			end
			return val
		end,
	},
	[Enums.SettingsKey.PhoneRecents] = {
		Check = function(val: {string})
			if typeof(val) ~= "table" then
				return {}
			end
			for i = #val, 1, -1 do
				if typeof(val[i]) ~= "string" then
					table.remove(val, i)
				end
			end
			return val
		end,
	},
	[Enums.SettingsKey.Notifications] = {
		Check = function(val)
			if typeof(val) ~= "table" then
				return {}
			end
			return val
		end,
	},
	[Enums.SettingsKey.Volumes] = {
		Check = function(val: {[Enums.SoundGroup]: number})
			if typeof(val) ~= "table" then
				val = {}
			end
			
			for _, enum in Enums.SoundGroup :: {[string]: number} do
				if not val[enum] then
					val[enum] = 1
				end
			end
			
			for enum, vol in val do
				if not Util.IsValid(Enums.SoundGroup, enum) then
					val[enum] = nil
				end
			end
			
			return val
		end,
	},
	[Enums.SettingsKey.SavedLoadouts] = {
		Check = function(val: EquipmentLoadout.Serialized)
			if typeof(val) ~= "table" then
				val = {}
			end
			
			for i, loadout in val do
				if typeof(loadout) ~= "table" then
					val[i] = nil
					continue
				end
				if typeof(i) ~= "string" then
					val[i] = nil
					continue
				end
				if not tonumber(i) then
					val[i] = nil
					continue
				end
				local numI = tonumber(i) :: number
				if numI < 0 or numI % 1 ~= 0 or numI > LoadoutSlots.MaxSlots then
					val[i] = nil
					continue
				end
				
				local valid = true
				for item, tier in loadout do
					if not Equipment[item] or not Equipment[item].Tiers[tier] then
						valid = false
						break
					end
				end

				if not valid then
					val[i] = nil
				end
			end

			return val
		end,
	},
	[Enums.SettingsKey.LastInsurance] = {
		Check = function(val: number): number?
			if not val then
				return nil
			end
			
			if not Util.IsValid(Enums.InsuranceTier, val) then
				return nil
			end
			
			return val
		end,
	},
	[Enums.SettingsKey.TemperatureUnits] = {
		Check = function(val: Enums.TemperatureUnits): Enums.TemperatureUnits
			if not enumCheck(val, Enums.TemperatureUnits) then
				return Enums.TemperatureUnits.Celsius
			end
			
			return val
		end,
	}
} :: {[Enums.SettingsKey] : {Check: (any) -> (any?)}}