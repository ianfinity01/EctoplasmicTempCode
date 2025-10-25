--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local CommandEnvironment = require(ReplicatedStorage.LaptopCode.Classes.CommandEnvironment)
local FSObject = require(ReplicatedStorage.LaptopCode.Classes.FSObject)
local FSFile = require(ReplicatedStorage.LaptopCode.Classes.File)

-- MODULES
local FS = require(ReplicatedStorage.LaptopCode.MainCode.FileSystem)
local Enums = require(ReplicatedStorage.Enums)

-- COMMANDS
local BaseCommand = require(ReplicatedStorage.LaptopCode.MainCode.BaseCommand)

local Command = {}
Command.Name = "echo"
Command.__index = Command

setmetatable(Command, BaseCommand)

export type Command = typeof(Command) & BaseCommand.Command

function Command.Execute(self: Command, env: CommandEnvironment.Class, ...: string)
	local params = {...}
	
	local i = 1
	for i = 1, #params do
		env:StdOut(params[i])
		if i < #params then
			env:StdOut(" ")
		end
	end
	env:StdOut("\n")
end

return Command :: Command