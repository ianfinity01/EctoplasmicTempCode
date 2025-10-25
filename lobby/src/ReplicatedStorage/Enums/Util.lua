--!strict
-- MODULES
local Enums = require(script.Parent)

-- INITIALIZATION
local Util = {}

-- FUNCTIONS
--[[
Parameters: EnumName (the name of the enum you are checking OR the enum (Enums.[whatever])), EnumItem (the value you are checking if is a part of the enum EnumName)
Returns: boolean (whether or not EnumItem is an enum item of enum EnumName)
]]
function Util.IsValid(EnumName: string | Enums.Enum, EnumItem: any): boolean
	for key, val in (typeof(EnumName) == "table" and EnumName or Enums[EnumName]) do
		if val == EnumItem then
			return true
		end
	end
	
	return false
end

--[[
Parameters: EnumName (the name of the enum you are checking OR the enum (Enums.[whatever])), EnumItem (the value you are checking if is a part of the enum EnumName)
Returns: string (the name associated to the value (Enums.[EnumName].[THE RETURNED NAME]))
]]
function Util.GetItemName(EnumName: string | Enums.Enum, EnumItem: number)
	for key, val in (typeof(EnumName) == "table" and EnumName or Enums[EnumName]) do
		if val == EnumItem then
			return key
		end
	end
	return nil
end

-- RETURN
return Util