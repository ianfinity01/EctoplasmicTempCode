--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)
local Maps = require(ReplicatedStorage.Data.Maps)
local Mutators = require(ReplicatedStorage.Data.Mutators)
local SeedManager = require(ServerScriptService.Modules.SeedManager)
local ChallengeDat = require(ReplicatedStorage.Data.Challenges)

-- CLASSES
local RoundDescription = require(ReplicatedStorage.Classes.Data.RoundDescription)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local QueueGroup = require(ServerScriptService.Classes.Data.QueueGroup)

-- CONSTANTS
local negativeMutators = {}
local positiveMutators = {}
local maps = {}

for mutator, dat in Mutators do
	if dat.Type == Enums.MutatorType.Negative then
		table.insert(negativeMutators, mutator)
	else
		table.insert(positiveMutators, mutator)
	end
end

for map, dat in Maps do
	table.insert(maps, map)
end


-- SERVICE DEF
local MapSelectionService = {
	Name = "MapSelectionService",
	Client = {
		RerollTime = Knit.CreateProperty(workspace:GetServerTimeNow()),
		Current = Knit.CreateProperty({
			MapMutators = {},
			Queues = {}
		}),
		Daily = Knit.CreateProperty(false),
		DailyRerollTime = Knit.CreateProperty(workspace:GetServerTimeNow()),
		Weekly = Knit.CreateProperty(false),
		WeeklyRerollTime = Knit.CreateProperty(workspace:GetServerTimeNow()),
		MainSeed = Knit.CreateProperty(false),
		DailySeed = Knit.CreateProperty(false),
		WeeklySeed = Knit.CreateProperty(false)
	},
	Daily = nil :: RoundDescription.Class?,
	Weekly = nil :: RoundDescription.Class?,
	Queues = {},
	MapMutators = {},
	MainSeed = nil :: number?,
	DailySeed = nil :: number?,
	WeeklySeed = nil :: number?,
	Config = {
		MapMutators = {
			NegativeChance = 0.3,
			PositiveChance = 0.1
		},
		RerollInterval = 15*60, -- 15 minutes
	}
}

export type Service = typeof(MapSelectionService)

--[[
Parameters: Random (the current Random object)
Returns: string? (a correctly weighted random mutator with weights as described in this service's config (nil if no modifier))
]]
function MapSelectionService.GenerateRandomMutator(self: Service, rand: Random): string?
	local mutator = nil

	local r = rand:NextNumber() - self.Config.MapMutators.NegativeChance
	if r < 0 then
		mutator = negativeMutators[rand:NextInteger(1, #negativeMutators)]
	elseif r < self.Config.MapMutators.PositiveChance then
		mutator = positiveMutators[rand:NextInteger(1, #positiveMutators)]
	end
	
	return mutator
end

function MapSelectionService.GetCurrentSeed(self: Service)
	return SeedManager.Seeds[Enums.SeedRerollType.Main]
end

function MapSelectionService._loadMaps(self: Service, seed: number?)	
	seed = seed or self:GetCurrentSeed()
	local rand = Random.new(seed)
	
	table.clear(self.MapMutators)
	table.clear(self.Queues)
	
	-- assign mutators to maps
	for map, dat in Maps do
		local mutator = self:GenerateRandomMutator(rand)
		
		self.MapMutators[map] = mutator
	end
	
	-- generate the queue options
	for _, difficulty in Enums.Difficulty :: {[string]: number} do
		local map = maps[rand:NextInteger(1, #maps)]
		local mutator = self.MapMutators[map]
		local option = RoundDescription.new(
			difficulty,
			map,
			mutator and {mutator} or {}
		)
		table.insert(self.Queues, option)
	end
	
	-- sort queue options first by difficulty, then mapsize, then alphabetical map name
	table.sort(self.Queues, function(a, b)
		local mapSize1 = a:GetMapData().MapSize
		local mapSize2 = b:GetMapData().MapSize
		return if b.difficulty ~= a.difficulty then
				b.difficulty > a.difficulty
			elseif mapSize2 ~= mapSize1 then
				mapSize2 > mapSize1
			else
				b.map > a.map
	end)
	
	-- serialize all the queue options
	local serializedQueues = {}
	for i, queue in self.Queues do
		serializedQueues[i] = queue:Serialize()
	end
	
	-- update
	self.Client.Current:Set({
		MapMutators = self.MapMutators,
		Queues = serializedQueues
	})
end

function MapSelectionService._loadDaily(self: Service, seed)
	local rand = Random.new(seed)
	
	local mutators = {}
	local options = table.clone(negativeMutators)
	
	for i = 1, ChallengeDat.DailyMutators do
		local ind = rand:NextInteger(1, #options)
		mutators[i] = table.remove(options, ind) :: string
	end

	local desc = RoundDescription.new(
		ChallengeDat.DailyDifficulty,
		maps[rand:NextInteger(1, #maps)],
		mutators
	)
	
	self.Daily = desc
	self.Client.Daily:Set(desc:Serialize())
end

function MapSelectionService._loadWeekly(self: Service, seed)
	local rand = Random.new(seed)

	local mutators = {}
	local options = table.clone(negativeMutators)

	for i = 1, ChallengeDat.WeeklyMutators do
		local ind = rand:NextInteger(1, #options)
		mutators[i] = table.remove(options, ind) :: string
	end

	local desc = RoundDescription.new(
		ChallengeDat.WeeklyDifficulty,
		maps[rand:NextInteger(1, #maps)],
		mutators
	)
	self.Weekly = desc

	self.Client.Weekly:Set(desc:Serialize())
end

function MapSelectionService._onSeedChange(self: Service, seedType: Enums.SeedRerollType)
	local seed = SeedManager.Seeds[seedType]
	local nextTime = SeedManager.NextTime[seedType]
	nextTime = (nextTime - os.time()) + workspace:GetServerTimeNow()
	
	if seedType == Enums.SeedRerollType.Daily then
		self.DailySeed = seed
		self.Client.DailySeed:Set(seed)
		self:_loadDaily(seed)
		self.Client.DailyRerollTime:Set(nextTime)
		QueueGroup.DeleteAll(function(group)
			return group.queueType == Enums.QueueType.Daily
		end)
	elseif seedType == Enums.SeedRerollType.Weekly then
		self.WeeklySeed = seed
		self.Client.WeeklySeed:Set(seed)
		self:_loadWeekly(seed)
		self.Client.WeeklyRerollTime:Set(nextTime)
		QueueGroup.DeleteAll(function(group)
			return group.queueType == Enums.QueueType.Weekly
		end)
	else
		self.MainSeed = seed
		self.Client.MainSeed:Set(seed)
		self:_loadMaps(seed)
		self.Client.RerollTime:Set(nextTime)
		QueueGroup.DeleteAll(function(group)
			return group.queueType == Enums.QueueType.Normal
		end)
	end
end


function MapSelectionService.KnitStart(self: Service)
	SeedManager.Start(self.Config.RerollInterval)
	
	for _, seedType in Enums.SeedRerollType :: {[string]: Enums.SeedRerollType} do
		self:_onSeedChange(seedType)
		
		SeedManager.Changed[seedType]:Connect(function()
			self:_onSeedChange(seedType)
		end)
	end
end

return MapSelectionService