--!strict
local enums = {
	PlantState = {
		Healthy = 1,
		Old = 2,
		Dead = 3
	},
	PlayerQuota = {
		MemoryQueue = 1,
		MemoryMatchmaking = 2,
		MemoryPrepareServer = 3,
		GetDataManagement = 4,
		SetDataManagement = 5,
		MemoryStatus = 6
	},
	ServerQuota = {
		GetFloorStatus = 1,
		SetFloorStatus = 2,
		MemoryMatchmaking = 3,
		GetPurchases = 4,
		UpdatePurchasesCombined = 5,
		FloorMemory = 6,
		MemoryRoundStatus = 7,
	},
	QueueType = {
		Normal = 0,
		Daily = 1,
		Weekly = 2
	},
	QueueMessageType = {
		ServerFound = 1
	},
	MapSize = {
		Small = 1,
		Medium = 2,
		Large = 3
	},
	Difficulty = {
		Rookie = 1,
		Intern = 2,
		Intermediate = 3,
		Professional = 4,
		Hell = 5
	},
	TempGaps = {
		Large = 3,
		Med = 2,
		Small = 1
	},
	HidingSpots = {
		All = 1,
		Most = 2,
		Some = 3,
		Few = 4
	},
	InteractRate = {
		Low = 1,
		Med = 2,
		High = 3,
		Extreme = 4
	},
	MutatorType = {
		Negative = 0,
		Positive = 1
	},
	SeedRerollType = {
		Main = 0,
		Daily = 1,
		Weekly = 2
	},
	PlayerDataKey = {
		DailyChallengeStatus = 1,
		WeeklyChallengeStatus = 2,
		LargeTransportTickets = 3,
		MassiveTransportTickets = 4,
		InsuranceTier = 5,
		InsuranceExpiration = 6,
		Credits = 7,
		XP = 8,
		Level = 9,
		LoadoutSlots = 10,
	},
	SettingsKey = {
		ComputerWallpaper = 1,
		CameraSensitivity = 2,
		CameraSmoothing = 3,
		TurnDirectionalTiltStrength = 4,
		MoveDirectionalTiltStrength = 5,
		KeyBinds = 6,
		CameraBobbingStrength = 7,
		ToggleCrouch = 8,
		LaptopFiles = 9,
		InstalledApps = 10,
		RegisteredApps = 11,
		ComputerWatermark = 12,
		ComputerClock = 13,
		LastInvites = 14,
		PhoneRecents = 15,
		Notifications = 16,
		Volumes = 17,
		SavedLoadouts = 18,
		LastInsurance = 19,
		TemperatureUnits = 20
	},
	PlayerState = {
		Offline = 0,
		OnRoblox = 1,
		Other = 2,
		InRound = 3,
		Appartment = 4
	},
	CameraOfsetterPriority = {
		Core = 0,
		External = 1,
		Effect = 2
	},
	KeyBind = {
		MoveForward = 0,
		MoveLeft = 1,
		MoveBackward = 2,
		MoveRight = 3,
		Sprint = 4,
		Crouch = 5,
		Phone = 6,
		InventorySlot1 = 7,
		InventorySlot2 = 8,
		InventorySlot3 = 9,
		ToggleChatType = 10,
		Interact = 11,
		UseItem = 12,
		DropItem = 13,
		ToggleFlashlight = 14,
		SpellBook = 15,
		SecondaryUseItem = 16
	},
	InviteMessageType = {
		Invite = 0,
		Uninvite = 1
	},
	InteractionTextPriority = {
		InteractionScreen = 0,
		Interaction = 1,
		Item = 2,
		Other = 3
	},
	ComputerFSObjType = {
		Unknown = -1,
		File = 0,
		Folder = 1
	},
	QueueGroupState = {
		Searching = 1,
		Handling = 2
	},
	MatchmakingStatus = {
		Queueing = 1,
		Searching = 2,
		Complete = 3
	},
	FloorMessageType = {
		AddPlayer = 1
	},
	ModifierType = {
		Add = 1,
		Multiply = 2,
		PostMultAdd = 3,
		PostAddMult = 4
	},
	InsuranceTier = {
		Basic = 1,
		Lite = 2,
		Supporter = 3,
		Partial = 4,
		Substantial = 5,
		Pro = 6,
		Ultra = 7,
		Full = 8
	},
	Realm = {
		Alive = 1,
		Spirit = 2
	},
	SoundGroup = {
		Master = 1,
		SFX = 2
	},
	Key = {
		LeftButton = 1,
		RightButton = 2,
		ScrollButton = 3,
		ScrollUp = 6,
		ScrollDown = 7
	},
	VanState = {
		Unloading = 1,
		Gone = 2, 
		Bailing = 3
	},
	ActionContextRemoteType = {
		New = 1,
		Cancel = 2,
		End = 3
	},
	ThermometerMode = {
		Min = 1,
		Avg = 2, 
		Max = 3
	},
	TemperatureUnits = {
		Fahrenheit = 0,
		Celsius = 1
	}
}

export type PlantState = number
export type PlayerQuota = number
export type ServerQuota = number
export type QueueType = number
export type QueueMessageType = number
export type MapSize = number
export type Difficulty = number
export type TempGaps = number
export type HidingSpots = number
export type InteractRate = number
export type MutatorType = number
export type SeedRerollType = number
export type PlayerDataKey = number
export type SettingsKey = number
export type PlayerState = number
export type CameraOfsetterPriority = number
export type KeyBind = number
export type InviteMessageType = number
export type InteractionTextPriority = number
export type ComputerFSObjType = number
export type QueueGroupState = number
export type MatchmakingStatus = number
export type FloorMessageType = number
export type ModifierType = number
export type InsuranceTier = number
export type Realm = number
export type SoundGroup = number
export type Key = number
export type VanState = number
export type ActionContextRemoteType = number
export type ThermometerMode = number
export type TemperatureUnits = number

export type Enum = typeof(enums.PlantState) |
			typeof(enums.PlayerQuota) |
			typeof(enums.ServerQuota) |
			typeof(enums.QueueType) |
			typeof(enums.QueueMessageType) |
			typeof(enums.MapSize) |
			typeof(enums.Difficulty) |
			typeof(enums.TempGaps) |
			typeof(enums.HidingSpots) |
			typeof(enums.HidingSpots) |
			typeof(enums.InteractRate) |
			typeof(enums.MutatorType) |
			typeof(enums.SeedRerollType) |
			typeof(enums.SettingsKey) |
			typeof(enums.PlayerDataKey) |
			typeof(enums.CameraOfsetterPriority) |
			typeof(enums.KeyBind) |
			typeof(enums.InviteMessageType) |
			typeof(enums.ComputerFSObjType) |
			typeof(enums.QueueGroupState) |
			typeof(enums.MatchmakingStatus) |
			typeof(enums.FloorMessageType) |
			typeof(enums.ModifierType) |
			typeof(enums.InsuranceTier) |
			typeof(enums.Realm) |
			typeof(enums.SoundGroup) |
			typeof(enums.Key) |
			typeof(enums.VanState) |
			typeof(enums.ActionContextRemoteType) |
			typeof(enums.ThermometerMode) |
			typeof(enums.TemperatureUnits)

--for _, EnumName in enums do
--	for ItemName, ItemValue in enums[EnumName] do
--		local meta = {
--			__concat = function(self, value)
--				error("attempt to concatenate (custom) EnumItem with "..typeof(value))
--			end,
--			__tostring = function(self)
--				return `Enum.{EnumName}.{ItemName}`
--			end,
--		}
--		local obj = setmetatable({}, meta)
--	end
--end

return enums