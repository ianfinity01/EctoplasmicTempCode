local Enums = require(game.ReplicatedStorage.Enums)

return {
	[Enums.Difficulty.Rookie] = {
		MaxHealth = 3,
		TempGaps = Enums.TempGaps.Large,
		Evidence = {
			Temperature = true,
			Other = 2
		},
		MissionControl = true,
		InteractRate = Enums.InteractRate.Low,
		Lure = 1,
		CreakyFloorboards = {
			[Enums.MapSize.Small] = 0,
			[Enums.MapSize.Medium] = 0,
			[Enums.MapSize.Large] = 0
		},
		HidingSpots = Enums.HidingSpots.All,
		ElectronicDetection = false
	},
	[Enums.Difficulty.Intern] = {
		MaxHealth = 2,
		TempGaps = Enums.TempGaps.Med,
		Evidence = {
			Temperature = true,
			Other = 2
		},
		MissionControl = false,
		InteractRate = Enums.InteractRate.Low,
		Lure = 0.75,
		CreakyFloorboards = {
			[Enums.MapSize.Small] = 2,
			[Enums.MapSize.Medium] = 3,
			[Enums.MapSize.Large] = 4
		},
		HidingSpots = Enums.HidingSpots.All,
		ElectronicDetection = false
	},
	[Enums.Difficulty.Intermediate] = {
		MaxHealth = 2,
		TempGaps = Enums.TempGaps.Med,
		Evidence = {
			Temperature = true,
			Other = 2
		},
		MissionControl = false,
		InteractRate = Enums.InteractRate.Med,
		Lure = 0.75,
		CreakyFloorboards = {
			[Enums.MapSize.Small] = 3,
			[Enums.MapSize.Medium] = 4,
			[Enums.MapSize.Large] = 5
		},
		HidingSpots = Enums.HidingSpots.Most,
		ElectronicDetection = true
	},
	[Enums.Difficulty.Professional] = {
		MaxHealth = 1,
		TempGaps = Enums.TempGaps.Small,
		Evidence = {
			Temperature = true,
			Other = 1
		},
		MissionControl = false,
		InteractRate = Enums.InteractRate.High,
		Lure = 0.5,
		CreakyFloorboards = {
			[Enums.MapSize.Small] = 4,
			[Enums.MapSize.Medium] = 5,
			[Enums.MapSize.Large] = 6
		},
		HidingSpots = Enums.HidingSpots.Some,
		ElectronicDetection = true
	},
	[Enums.Difficulty.Hell] = {
		MaxHealth = 1,
		TempGaps = Enums.TempGaps.Small,
		Evidence = {
			Temperature = false,
			Other = 1
		},
		MissionControl = false,
		InteractRate = Enums.InteractRate.Extreme,
		Lure = 0.25,
		CreakyFloorboards = {
			[Enums.MapSize.Small] = 6,
			[Enums.MapSize.Medium] = 8,
			[Enums.MapSize.Large] = 10
		},
		HidingSpots = Enums.HidingSpots.Few,
		ElectronicDetection = true
	}
}