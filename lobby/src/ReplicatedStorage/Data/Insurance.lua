-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

return {
	[Enums.InsuranceTier.Basic] = {
		Price = 500,
		Coverage = 0.1
	},
	[Enums.InsuranceTier.Lite] = {
		Price = 1000,
		Coverage = 0.2
	},
	[Enums.InsuranceTier.Supporter] = {
		Price = nil,
		Coverage = 0.25
	},
	[Enums.InsuranceTier.Partial] = {
		Price = 1500,
		Coverage = 0.3
	},
	[Enums.InsuranceTier.Substantial] = {
		Price = 3000,
		Coverage = 0.5
	},
	[Enums.InsuranceTier.Pro] = {
		Price = 5000,
		Coverage = 0.65
	},
	[Enums.InsuranceTier.Ultra] = {
		Price = 10000,
		Coverage = 0.80
	},
	[Enums.InsuranceTier.Full] = {
		Price = 15000,
		Coverage = 1
	}
}