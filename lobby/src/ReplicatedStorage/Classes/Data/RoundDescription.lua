--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil = require(ReplicatedStorage.Enums.Util)
local MapData = require(ReplicatedStorage.Data.Maps)
local MutatorData = require(ReplicatedStorage.Data.Mutators)
local Difficulties = require(ReplicatedStorage.Data.Difficulties)
local RewardMultipliers = require(ReplicatedStorage.Data.RewardMultipliers)

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)

local RoundDescription = {}
RoundDescription.__index = RoundDescription
setmetatable(RoundDescription, ParentClass)

-- TYPEDEF
export type Class = typeof(setmetatable({}::{
	difficulty: Enums.Difficulty,
	map: string,
	mutators: {string}
}, RoundDescription)) & ParentClass.Class
export type Serialized = {
	difficulty: Enums.Difficulty,
	map: string,
	mutators: {string}
}

function RoundDescription.new(difficulty: Enums.Difficulty, map: string, mutators: {string}): Class
	local self = setmetatable({}, RoundDescription) :: Class
	self:_init(difficulty, map, mutators)
	
	return self
end

function RoundDescription._init(self: Class, difficulty: Enums.Difficulty, map: string, mutators: {string})
	ParentClass._init(self)
	
	if not MapData[map] then
		error("Invalid map in creation of RoundDescription")
	end
	for _, mutator in mutators do
		if not MutatorData[mutator] then
			error(`Invalid mutator '{mutator}' in creation of RoundDescription`)
		end
	end
	
	self.difficulty = difficulty
	self.map = map
	self.mutators = mutators
end

function RoundDescription.GetMapData(self: Class)
	return MapData[self.map]
end

function RoundDescription.GetDifficultyMultiplier(self: Class): number
	return RewardMultipliers.Difficulty[self.difficulty]
end

function RoundDescription.GetMapSizeBonus(self: Class): number
	local mapData = self:GetMapData()
	
	return RewardMultipliers.MapSize[mapData.MapSize]
end

function RoundDescription.GetMutatorBonuses(self: Class): {{}}
	local ret = {} :: {{any}}
	
	for _, mutator in self.mutators do
		local mutatorDat = MutatorData[mutator]

		if mutatorDat.Bonus then
			table.insert(ret, {mutator, mutatorDat.Bonus} :: {any})
		end
	end

	return ret
end

function RoundDescription.CalculateMultiplier(self: Class): number
	local multiplier = self:GetDifficultyMultiplier()
	multiplier += self:GetMapSizeBonus()
	
	for _, mutator in self.mutators do
		local mutatorDat = MutatorData[mutator]
		
		if mutatorDat.Bonus then
			multiplier += mutatorDat.Bonus
		end
	end
	
	return multiplier
end

function RoundDescription.Serialize(self: Class): Serialized
	return {
		difficulty = self.difficulty,
		map = self.map,
		mutators = self.mutators
	}
end

function RoundDescription.fromSerialized(serialization: Serialized): Class
	return RoundDescription.new(serialization.difficulty, serialization.map, serialization.mutators)
end

return RoundDescription