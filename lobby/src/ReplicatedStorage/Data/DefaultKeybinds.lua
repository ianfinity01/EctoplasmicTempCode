--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

return {
	[Enums.KeyBind.MoveForward] = {Enum.KeyCode.W},
	[Enums.KeyBind.MoveLeft] = {Enum.KeyCode.A},
	[Enums.KeyBind.MoveBackward] = {Enum.KeyCode.S},
	[Enums.KeyBind.MoveRight] = {Enum.KeyCode.D},
	[Enums.KeyBind.Sprint] = {Enum.KeyCode.LeftShift},
	[Enums.KeyBind.Crouch] = {Enum.KeyCode.C, Enum.KeyCode.LeftControl},
	[Enums.KeyBind.Phone] = {Enum.KeyCode.F},
	[Enums.KeyBind.InventorySlot1] = {Enum.KeyCode.One},
	[Enums.KeyBind.InventorySlot2] = {Enum.KeyCode.Two},
	[Enums.KeyBind.InventorySlot3] = {Enum.KeyCode.Three},
	[Enums.KeyBind.ToggleChatType] = {Enum.KeyCode.B},
	[Enums.KeyBind.Interact] = {Enums.Key.LeftButton},
	[Enums.KeyBind.UseItem] = {Enums.Key.RightButton},
	[Enums.KeyBind.DropItem] = {Enum.KeyCode.G},
	[Enums.KeyBind.ToggleFlashlight] = {Enum.KeyCode.T},
	[Enums.KeyBind.SpellBook] = {Enum.KeyCode.R},
	[Enums.KeyBind.SecondaryUseItem] = {Enum.KeyCode.E}
} :: {[Enums.KeyBind]: {Enum.KeyCode | Enums.Key}}