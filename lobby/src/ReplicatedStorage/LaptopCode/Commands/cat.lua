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
Command.Name = "cat"
Command.__index = Command

setmetatable(Command, BaseCommand)

export type Command = typeof(Command) & BaseCommand.Command

function Command.Execute(self: Command, env: CommandEnvironment.Class, ...: string)
	local params = {...}
	
	if #params == 0 then
		while not env:EOF() do
			env:StdOut(env:ReadInput() or "")
		end
	end
	
	for _, param in params do
		local results
		local s, e = pcall(function()
			results = FS:MultiAtPath(param, env.path)
		end)
		
		for _, r in results do
			local result = r :: FSObject.Class
			if result:GetType() ~= Enums.ComputerFSObjType.File then
				env:StdErr(`{result:GetName()}: Is a directory`)
			else
				local content
				local s, e = pcall(function()
					content = (result :: FSFile.Class):Read()
				end)
				
				if not s then
					env:StdErr(e)
					continue
				end
				
				env:StdOut(content)
			end
		end
	end
end

return Command :: Command