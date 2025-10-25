-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

return {
	DailyDifficulty = Enums.Difficulty.Hell,
	WeeklyDifficulty = Enums.Difficulty.Hell,
	DailyMutators = 2,
	WeeklyMutators = 3,
	DailyAttempts = 3,
	WeeklyAttempts = 4,
	DailyRewards = {
		EXP = 1000,
		Credits = 1000
	},
	WeeklyRewards = {
		EXP = 3000,
		Credits = 2000
	}
}