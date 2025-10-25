--!strict
local Enums = require(game.ReplicatedStorage.Enums)

export type Mutator = {
	Description: string,
	Bonus: number?,
	Type: Enums.MutatorType,
	Icon: string
}

return {
	["Old House"] = {
		Description = "The map has considerably more creaky floor boards than usual.",
		Bonus = 0.15,
		Type = Enums.MutatorType.Negative,
		Icon = "rbxassetid://16944959814"
	},
	["Late Night"] = {
		Description = "You arrive to the map tired, and consequently have less stamina.",
		Bonus = 0.2,
		Type = Enums.MutatorType.Negative,
		Icon = "rbxassetid://16944951935"
	},
	["Lived In"] = {
		Description = "All throwable objects start at randomized positions; the owners of this house must have left in a hurry.",
		Bonus = 0.15,
		Type = Enums.MutatorType.Negative,
		Icon = "rbxassetid://16944957446"
	},
	["Limited Transport"] = {
		Description = "There was a mix-up transporting your equipment, you have only the starter gear.",
		Bonus = 0.2,
		Type = Enums.MutatorType.Negative,
		Icon = "rbxassetid://16944955225"
	},
	["Chaotic"] = {
		Description = "The ghost generates chaos faster.",
		Bonus = 0.2,
		Type = Enums.MutatorType.Negative,
		Icon = "rbxassetid://16944937040"
	},
	["Demonic"] = {
		Description = "The ghost is unusually agressive today, you're going to have a bad day.",
		Bonus = 0.15,
		Type = Enums.MutatorType.Negative,
		Icon = "rbxassetid://16944943774"
	},
	["Unlocked"] = {
		Description = "Surprisingly, the front door is not locked... unless the ghost is hunting. You are safe outside.",
		Type = Enums.MutatorType.Positive,
		Icon = "rbxassetid://16944961818"
	},
	["Quiet"] = {
		Description = "There considerably less creaky floorboards in the map.",
		Type = Enums.MutatorType.Positive,
		Icon = "rbxassetid://16944961818"
	},
	["Energized"] = {
		Description = "You had one too many cups of coffee beforehand. The good news is you have more stamina.",
		Type = Enums.MutatorType.Positive,
		Icon = "rbxassetid://16944946787"
	},
	["High Value"] = {
		Description = "You get a bonus on the experience you earn this hunt.",
		Type = Enums.MutatorType.Positive,
		Icon = "rbxassetid://16944949140"
	}
} :: {[string]: Mutator}