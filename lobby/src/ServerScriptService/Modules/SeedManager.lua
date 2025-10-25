--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

local SeedManager = {}
SeedManager.Seeds = {}
SeedManager.NextTime = {}
SeedManager.Changed = {} :: {[Enums.SeedRerollType]: EventEmitter.Class<number>}
SeedManager.Started = false

local intervals = {
	[Enums.SeedRerollType.Daily] = 24*60*60,
	[Enums.SeedRerollType.Weekly] = 7*24*60*60
}

--[[
Parameters: number (the interval (in seconds) between rerolls on the main seed)
Starts up this system, can only be called once without throwing an error
Initializes SeedManager.Seeds, SeedManager.NextTime, and SeedManager.Changed
]]
function SeedManager.Start(interval: number)
	if SeedManager.Started then
		error("SeedManager already started!")
	end
	SeedManager.Started = true

	intervals[Enums.SeedRerollType.Main] = interval

	for _, seedType in Enums.SeedRerollType :: {[string]: number} do
		SeedManager.Changed[seedType] = EventEmitter.new()
		SeedManager._startLoop(seedType)
	end
end

--[[
Parameters: Enums.SeedRerollType (the seed type to calculate)
Returns: integer (the seed based on the current time)
]]
function SeedManager.CalculateSeed(seedType: Enums.SeedRerollType): number
	return math.floor(os.time()/intervals[seedType])
end

--[[
Parameters: Enums.SeedRerollType (the seed type to calculate), integer (the seed to calculate the time for)
Returns: number (the os.time at which this seed will be the current seed for the specified seedType)
]]
function SeedManager.NextSeedTime(seedType: Enums.SeedRerollType, seed: number): number
	return seed*intervals[seedType]
end

function SeedManager._startLoop(seedType: Enums.SeedRerollType)
	SeedManager._update(seedType)
	
	task.spawn(function()
		while true do
			task.wait(SeedManager.NextTime[seedType] - os.time())
			
			SeedManager._progressSeed(seedType)
		end
	end)
end

function SeedManager._update(seedType: Enums.SeedRerollType)
	local seed = SeedManager.CalculateSeed(seedType)
	SeedManager._setSeed(seedType, seed)
end

function SeedManager._progressSeed(seedType: Enums.SeedRerollType)
	local seed = SeedManager.Seeds[seedType] + 1
	SeedManager._setSeed(seedType, seed)
end

function SeedManager._setSeed(seedType: Enums.SeedRerollType, seed: number)
	SeedManager.NextTime[seedType] = SeedManager.NextSeedTime(seedType, seed + 1)
	
	if SeedManager.Seeds[seedType] == seed then
		return
	end
	
	SeedManager.Seeds[seedType] = seed
	SeedManager.Changed[seedType]:Emit(seed)
end

return SeedManager