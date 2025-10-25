--!strict
local dat = {
	["Flashlight"] = {
		Tiers = { 
			Old = {
				Price = 75,
				Level = 0
			},
			Used = {
				Price = 125,
				Level = 25
			},
			New = {
				Price = 200,
				Level = 50
			},
		}
	},
	["EMF Reader"] = {
		Tiers = { 
			Old = {
				Price = 50,
				Level = 2
			},
			Used = {
				Price = 100,
				Level = 20
			},
			New = {
				Price = 175,
				Level = 42
			},
		}
	},
	["Thermometer"] = {
		Tiers = { 
			Old = {
				Price = 75,
				Level = 4
			},
			Used = {
				Price = 125,
				Level = 22
			},
			New = {
				Price = 200,
				Level = 44
			},
		}
	},
	["Geiger Counter"] = {
		Tiers = { 
			Old = {
				Price = 100,
				Level = 6
			},
			Used = {
				Price = 150,
				Level = 36
			},
			New = {
				Price = 225,
				Level = 60
			},
		}
	},
	["UV Goggles"] = {
		Tiers = { 
			Old = {
				Price = 75,
				Level = 8
			},
			Used = {
				Price = 125,
				Level = 27
			},
			New = {
				Price = 200,
				Level = 58
			},
		}
	},
	["Cursed Mirror"] = {
		Tiers = { 
			Regular = {
				Price = 125,
				Level = 12
			}
		}
	},
	["Camcorder"] = {
		Tiers = { 
			Old = {
				Price = 125,
				Level = 10
			},
			Used = {
				Price = 175,
				Level = 34
			},
			New = {
				Price = 250,
				Level = 64
			},
		}
	},
	["Lighter"] = {
		Tiers = { 
			Regular = {
				Price = 75,
				Level = 16
			}
		}
	},
	["Candle"] = {
		Tiers = { 
			Old = {
				Price = 60,
				Level = 18
			},
			Used = {
				Price = 115,
				Level = 32
			},
			New = {
				Price = 190,
				Level = 52
			},
		}
	},
	["Amulet"] = {
		Tiers = { 
			Old = {
				Price = 200,
				Level = 30
			},
			Used = {
				Price = 300,
				Level = 48
			},
			New = {
				Price = 450,
				Level = 66
			},
		}
	},
	["Flash Camera"] = {
		Tiers = { 
			Old = {
				Price = 100,
				Level = 14
			},
			Used = {
				Price = 150,
				Level = 38
			},
			New = {
				Price = 225,
				Level = 70
			},
		}
	},
	["Light Stand"] = {
		Tiers = { 
			Old = {
				Price = 150,
				Level = 62
			},
			Used = {
				Price = 200,
				Level = 72
			},
			New = {
				Price = 275,
				Level = 78
			},
		}
	},
	["Chaos Scanner"] = {
		Tiers = { 
			Old = {
				Price = 150,
				Level = 42
			},
			Used = {
				Price = 200,
				Level = 56
			},
			New = {
				Price = 275,
				Level = 70
			},
		}
	},
	["Chaos Sealer"] = {
		Tiers = { 
			Old = {
				Price = 100,
				Level = 47
			},
			Used = {
				Price = 200,
				Level = 58
			},
			New = {
				Price = 325,
				Level = 76
			},
		}
	},
	["Spirit Box"] = {
		Tiers = { 
			Old = {
				Price = 75,
				Level = 11
			},
			Used = {
				Price = 125,
				Level = 29
			},
			New = {
				Price = 200,
				Level = 47
			},
		}
	},
	["Writing Book"] = {
		Tiers = { 
			Regular = {
				Price = 100,
				Level = 13
			}
		}
	}
}

export type EquipmentName = keyof<typeof(dat)>

export type Data = {
	[EquipmentName]: {
		Tiers: {
			[string]: {
				Price: number,
				Level: number
			}
		}
	}
}

return dat :: Data