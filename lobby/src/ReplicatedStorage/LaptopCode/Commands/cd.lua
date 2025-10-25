--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local CommandEnvironment = require(ReplicatedStorage.LaptopCode.Classes.CommandEnvironment)

-- MODULES
local FS = require(ReplicatedStorage.LaptopCode.MainCode.FileSystem)

-- COMMANDS
local BaseCommand = require(ReplicatedStorage.LaptopCode.MainCode.BaseCommand)

local Command = {}
Command.Name = "cd"
Command.__index = Command

setmetatable(Command, BaseCommand)

export type Command = typeof(Command) & BaseCommand.Command

function Command.Execute(self: Command, env: CommandEnvironment.Class, path: string)
	local target = FS:AtPath(path, env.path)
	env.path = target:GetPath()
end

return Command :: Command