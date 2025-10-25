--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local CommandEnvironment = require(ReplicatedStorage.LaptopCode.Classes.CommandEnvironment)

-- COMMANDS
local BaseCommand = require(ReplicatedStorage.LaptopCode.MainCode.BaseCommand)

local Command = {}
Command.Name = "clear"
Command.__index = Command

setmetatable(Command, BaseCommand)

export type Command = typeof(Command) & BaseCommand.Command

function Command.Execute(self: Command, env: CommandEnvironment.Class, path: string)
	env:ClearTerminal()
end

return Command :: Command