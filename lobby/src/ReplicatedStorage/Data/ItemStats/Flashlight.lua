--!strict
return {
	New = {
		Brightness = 0.8,
		Angle = 60,
		Range = 40
	},
	Used = {
		Brightness = 0.6,
		Angle = 50,
		Range = 35
	},
	Old = {
		Brightness = 0.4,
		Angle = 40,
		Range = 30
	}
} :: {
	[string]: {
		Brightness: number,
		Range: number,
		Angle: number
	}
}