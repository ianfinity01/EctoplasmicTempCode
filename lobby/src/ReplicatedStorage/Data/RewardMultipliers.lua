local Enums = require(game.ReplicatedStorage.Enums)

return {
	Difficulty = {
		[Enums.Difficulty.Rookie] = 0.5,
		[Enums.Difficulty.Intern] = 0.75,
		[Enums.Difficulty.Intermediate] = 1,
		[Enums.Difficulty.Professional] = 1.35,
		[Enums.Difficulty.Hell] = 1.8
	},
	MapSize = {
		[Enums.MapSize.Small] = 0,
		[Enums.MapSize.Medium] = 0.1,
		[Enums.MapSize.Large] = 0.2
	}
}