-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

return {
	{
		Enums.ComputerFSObjType.Folder,
		"bin",
		700,
		true,
		{}
	},
	{
		Enums.ComputerFSObjType.Folder,
		"etc",
		700,
		true,
		{}
	},
	{
		Enums.ComputerFSObjType.Folder,
		"sys",
		700,
		true,
		{}
	},
	{
		Enums.ComputerFSObjType.Folder,
		"tmp",
		777,
		true,
		{}
	},
	{
		Enums.ComputerFSObjType.Folder,
		"lib",
		700,
		true,
		{}
	},
	{
		Enums.ComputerFSObjType.Folder,
		"home",
		755,
		true,
		{
			{
				Enums.ComputerFSObjType.Folder,
				"usr",
				700,
				false,
				{
					{
						Enums.ComputerFSObjType.Folder,
						"Desktop",
						755,
						false,
						{}
					},
					{
						Enums.ComputerFSObjType.Folder,
						"Documents",
						755,
						false,
						{
							{
								Enums.ComputerFSObjType.File,
								"Welcome.txt",
								755,
								false,
								"Welcome to EctOS!"
							}
						}
					}
				}
			}
		}
	}
}