--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local CommandEnvironment = require(ReplicatedStorage.LaptopCode.Classes.CommandEnvironment)

local Command = {}
Command.Name = "BaseCommand"
Command.__index = Command

export type Command = typeof(Command)

function Command.Execute(self: Command, env: CommandEnvironment.Class, ...: string)
	
end

return Command :: Command