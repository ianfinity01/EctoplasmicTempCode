--!strict
return {
	New = {
		Static = 0.8,
		Vertical = 0.97,
		FOV = 80,
		NVContrast = 0.5,
		NVColor = Color3.fromRGB(159, 156, 156),
		NVSaturation = -0.6,
		NVBrightness = 0.3,
		NVAmbient = Color3.fromRGB(81, 81, 81),
		IntroTime = 0.35,
		StaticVolume = 0.05
	},
	Used = {
		Static = 0.65,
		Vertical = 0.95,
		FOV = 70,
		NVContrast = 0.3,
		NVColor = Color3.fromRGB(28, 140, 23),
		NVSaturation = 0,
		NVBrightness = 0.2,
		NVAmbient = Color3.new(0.223529, 0.223529, 0.223529),
		IntroTime = 1,
		StaticVolume = 0.1
	},
	Old = {
		Static = 0.5,
		Vertical = 0.93,
		FOV = 60,
		NVContrast = 0.2,
		NVColor = Color3.fromRGB(17, 88, 14),
		NVSaturation = 0,
		NVBrightness = 0.2,
		NVAmbient = Color3.new(0.2, 0.2, 0.2),
		IntroTime = 2,
		StaticVolume = 0.2
	}
} :: {
	[string]: {
		Static: number,
		Vertical: number,
		FOV: number,
		NVColor: Color3,
		NVSaturation: number,
		NVBrightness: number,
		NVContrast: number,
		NVAmbient: Color3,
		IntroTime: number,
		StaticVolume: number
	}
}