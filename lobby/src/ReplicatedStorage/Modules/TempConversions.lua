--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

local module = {}
export type Module = typeof(module)

function module.ToFahrenheit(self: Module, celsius: number)
	return celsius * 9/5 + 32
end

function module.ToCelsius(self: Module, fahrenheit: number)
	return (fahrenheit - 32) * 5/9
end

function module.Convert(self: Module, temperature: number, from: Enums.TemperatureUnits, to: Enums.TemperatureUnits): number
	if from == to then
		return temperature
	end
	
	if to == Enums.TemperatureUnits.Celsius then
		return self:ToCelsius(temperature)
	else
		return self:ToFahrenheit(temperature)
	end
end

return module