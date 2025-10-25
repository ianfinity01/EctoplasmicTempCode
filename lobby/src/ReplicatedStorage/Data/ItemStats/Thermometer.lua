--!strict
return {
	New = {
		AvgOnly = false,
		Rate = 3,
		Noise = 1
	},
	Used = {
		AvgOnly = false,
		Rate = 2,
		Noise = 3
	},
	Old = {
		AvgOnly = true,
		Rate = 1,
		Noise = 5
	}
} :: {
	[string]: {
		AvgOnly: boolean,
		Rate: number,
		Noise: number
	}
}