--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local CommandEnvironment = require(ReplicatedStorage.LaptopCode.Classes.CommandEnvironment)
local FSObject = require(ReplicatedStorage.LaptopCode.Classes.FSObject)

-- MODULES
local FS = require(ReplicatedStorage.LaptopCode.MainCode.FileSystem)
local Enums = require(ReplicatedStorage.Enums)

-- COMMANDS
local BaseCommand = require(ReplicatedStorage.LaptopCode.MainCode.BaseCommand)

local Command = {}
Command.Name = "ls"
Command.__index = Command

setmetatable(Command, BaseCommand)

export type Command = typeof(Command) & BaseCommand.Command
export type lsSettings = {
	long: boolean?,
	all: boolean?,
	directoriesFirst: boolean?,
	capitalLettersFirst: boolean?,
	slashAfterFolder: boolean?
}

function Command.DisplayLongSingle(self: Command, env: CommandEnvironment.Class, target: FSObject.Class, lsSettings: lsSettings)
	local name = target:GetName()
	local isFolder = target:GetType() == Enums.ComputerFSObjType.Folder
	if lsSettings.slashAfterFolder and isFolder then
		name ..= "/"
	end
	
	env:StdOut(isFolder and "d" or "-")
	
	local permsRaw = target:GetPermissions()
	local perms = {math.floor(permsRaw/100), math.floor(permsRaw/10) % 10, permsRaw % 10}
	
	for _, perm in perms do
		local r, w, e = math.floor(perm/4)%2 == 1, math.floor(perm/2)%2 == 1, perm%2 == 1
		env:StdOut(`{r and 'r' or '-'}{w and 'w' or '-'}{e and 'e' or '-'}`)
	end
	
	local owner = target:IsRootOwner() and "root" or "usr"
	env:StdOut(" "..owner.." "..owner.." ")
	
	local s = tostring(target:GetSize())
	while s:len() < 5 do
		s = " "..s
	end
	
	env:StdOut(s.." ")	
	env:StdOut(name.."\n")
end

function Command.Display(self: Command, env: CommandEnvironment.Class, targets: {string}, lsSettings: lsSettings)
	local results = {} :: {{header: string, total: number, toDisplay: {FSObject.Class}}}
	for _, target in targets do
		local list = {}
		local total = 0
		
		local objs: {FSObject.Class}
		local s, e = pcall(function()
			objs = FS:MultiAtPath(target, env.path)
		end)
		if not s then
			env:StdErr(e)
			continue
		end
		
		local isFolder
		for _, obj in objs do
			isFolder = (obj :: FSObject.Class):GetType() == Enums.ComputerFSObjType.Folder
			if isFolder then
				local children
				local s, e = pcall(function()
					children = (obj :: FSObject.FSFolder):GetChildren()
				end)
				if not s then
					env:StdErr(e)
					continue
				end
				
				for _, child in children do
					if not lsSettings.all and (child :: FSObject.Class):GetName():sub(1,1) == "." then
						continue
					end
					
					table.insert(list, child :: FSObject.Class)
					total += (child :: FSObject.Class):GetSize()
				end
			else
				table.insert(list, obj :: FSObject.Class)
				total += (obj :: FSObject.Class):GetSize()
			end
		end
		
		local header = (#results > 1 or isFolder) and target or ""
		table.insert(results, {
			header = header,
			total = total,
			toDisplay = list
		})
	end
	
	local i = 1
	for i = 1, #results do
		local result = results[i]
		if result.header ~= "" then
			if #results > 1 then
				env:StdOut(result.header..":\n")
			end
			if lsSettings.long then
				env:StdOut("total: "..result.total.."\n")
			end
		end
		
		table.sort(result.toDisplay, function(a, b)
			if lsSettings.directoriesFirst then
				local af = a:GetType() == Enums.ComputerFSObjType.Folder
				local bf = b:GetType() == Enums.ComputerFSObjType.Folder
				if af and not bf then
					return true
				elseif bf and not af then
					return false
				end
			end
			
			return a:GetName() < b:GetName()
		end)
		
		local j = 1
		for j = 1, #result.toDisplay do
			local obj = result.toDisplay[j]
			if lsSettings.long then
				self:DisplayLongSingle(env, obj :: FSObject.Class, lsSettings)
			else
				local name = obj:GetName()
				if lsSettings.slashAfterFolder and obj:GetType() == Enums.ComputerFSObjType.Folder then
					name ..= "/"
				end
				
				env:StdOut(name.."\n")
			end
		end
		if i < #results then
			env:StdOut("\n")
		end
	end
end

function Command.Execute(self: Command, env: CommandEnvironment.Class, ...: string)
	local lsSettings: lsSettings = {
		
	}
	local targets = {}
	for _, param in {...} do
		if param == "-l" then
			lsSettings.long = true
		elseif param == "-a" then
			lsSettings.all = true
		elseif param == "--group-directories-first" then
			lsSettings.directoriesFirst = true
		elseif param == "-F" then
			lsSettings.slashAfterFolder = true
		else
			table.insert(targets, param)
		end
	end

	if #targets == 0 then
		targets = {""}
	end
	
	self:Display(env, targets, lsSettings)
end

return Command :: Command