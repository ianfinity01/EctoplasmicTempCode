local Enums = require(game.ReplicatedStorage.Enums)

export type Map = {
	MapSize: Enums.MapSize,
	Image: string,
	LevelRequirement: number
}

return {
	["Montrose Streethouse"] = {
		MapSize = Enums.MapSize.Small,
		Image = "rbxassetid://16640173650",
		LevelRequirement = 0
	}
} :: {[string]: Map}