--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HTTPService = game:GetService("HttpService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CLASSES
local ComputerFile = require(ReplicatedStorage.LaptopCode.Classes.File)
local FSObject = require(ReplicatedStorage.LaptopCode.Classes.FSObject)

local FS = {}

export type Module = typeof(FS)

function FS.Load(self: Module, fsSerialization: {}, parent: FSObject.FSFolder?)
	parent = parent or FSObject.ROOT_FOLDER
	
	if typeof(fsSerialization) ~= "table" then
		error("Invalid serialization, must be a table, got: "..fsSerialization)
	end
	
	local objType, fileName, permissions, rootOwner, data = fsSerialization[1], fsSerialization[2], fsSerialization[3], fsSerialization[4], fsSerialization[5]

	if typeof(fileName) ~= "string" then
		error("Filename not specified or not a string! Got: "..fileName)
	end
	if not FSObject.AreValidPermissions(permissions) then
		error("Permissions on file must be valid number, got: "..data)
	end
	if rootOwner and typeof(rootOwner) ~= "boolean" then
		error("RootOwner must be nil or boolean, got: "..rootOwner)
	end

	if objType == Enums.ComputerFSObjType.File then
		if data and typeof(data) ~= "string" then
			error("Data on file must be string or nil, got: "..data)
		end
		
		local file = ComputerFile.new(fileName, permissions, parent :: FSObject.FSFolder, data or "", rootOwner)
	elseif objType == Enums.ComputerFSObjType.Folder then
		local folder = FSObject.CreateFolder(fileName, permissions, parent :: FSObject.FSFolder, rootOwner, true)
		
		if data and typeof(data) ~= "table" then
			error("Data on folder must be a table or nil, got: "..data)
		end
		
		local errors = {}
		for _, child in data do
			local s,e = pcall(function()
				self:Load(child, folder)
			end)
			if not s then
				table.insert(errors, e)
			end
		end
		
		if #errors > 0 then
			error(`Issue(s) with serialization whilst handling children of {fileName}:\n\t{table.concat(errors,"\n\t")}`)
		end
	end
end

function FS.CreateFile(self: Module, name: string, folder: FSObject.FSFolder, data: string?, permissions: number?, rootOwner: boolean?): ComputerFile.Class
	return ComputerFile.new(name, permissions or 755, folder, data or "", rootOwner)
end

function FS.CreateFolder(self: Module, name: string, folder: FSObject.FSFolder, permissions: number?, rootOwner: boolean?): FSObject.FSFolder
	return FSObject.CreateFolder(name, permissions or 755, folder, rootOwner)
end

function FS._pathAndCtxToSteps(self: Module, path: string, ctx: string?): {string}
	local pathCtx: string = ctx or ""
	local pathSteps = string.split(path, self:GetPathSeparator())
	if pathSteps[1] == "" then
		table.remove(pathSteps, 1)
		if #pathSteps > 1 then -- started with a /
			pathCtx = ""
		end
	end
	if pathSteps[1] == "~" or pathSteps[1] == "~usr" then
		table.remove(pathSteps, 1)
		pathCtx = "/home/usr/"
	end
	
	local steps = string.split(pathCtx, self:GetPathSeparator())
	for _, step in pathSteps do
		table.insert(steps, step)
	end
	
	return steps
end

function FS.AtPath(self: Module, path: string, ctx: string?, createLast: Enums.ComputerFSObjType?, createAll: boolean?): FSObject.Class
	if createAll and not createLast then
		error("CreateAll can only be true if createLast is specified")
	end
	if createLast and (createLast ~= Enums.ComputerFSObjType.File and createLast ~= Enums.ComputerFSObjType.Folder) then
		error("CreateLast must either be Enums.ComputerFSObjType.File or Enums.ComputerFSObjType.Folder")
	end
	
	local file: FSObject.Class = FSObject.ROOT_FOLDER
	
	local steps = self:_pathAndCtxToSteps(path, ctx)
	
	for i = 1, #steps do
		local step = steps[i]
		if file:GetType() ~= Enums.ComputerFSObjType.Folder then
			error(`"{file:GetName()}": Not a directory (os error 20)\n`)
		end
		if step == "" then
			continue 
		end
		local folder = file :: FSObject.FSFolder
		local r,w,e = folder:GetMyPermissions()
		if not e then
			error("Permission denied (os error 13\n)")
		end
		local foundFile = folder:GetChild(step)
		local nextFile
		if foundFile then
			nextFile = foundFile
		else
			if i == #steps and createLast then
				if createLast == Enums.ComputerFSObjType.Folder then
					nextFile = FS:CreateFolder(step, folder)
				else
					nextFile = FS:CreateFile(step, folder)
				end
			elseif i < #steps and createAll then
				nextFile = FS:CreateFolder(step, folder)
			else
				error(`No such file or directory (os error 2)\n`)
			end
		end
		
		file = nextFile
	end
	return file
end

local escapedChars = {"(",")",".","%","+","-","?","[","]","^","$"}
function FS._convertStarMatch(self: Module, match: string)
	local out = ""
	for i = 1, match:len() do
		local char = string.sub(match, i, i)
		if char == "*" then
			out ..= ".*"
		elseif table.find(escapedChars, char) then
			out ..= "%"..char
		else
			out ..= char
		end
	end
	
	return out
end

function FS._multiAtPathStep(self: Module, steps: {string}, ind: number, file: FSObject.Class, out: {FSObject.Class})
	if ind > #steps then
		table.insert(out, file)
		return
	end
	local step = steps[ind]
	
	if file:GetType() ~= Enums.ComputerFSObjType.Folder then
		error(`"{file:GetName()}": Not a directory (os error 20)\n`)
	end
	
	if step == "" then
		FS:_multiAtPathStep(steps, ind + 1, file, out)
		return
	end
	
	local folder = file :: FSObject.FSFolder
	local r,w,e = folder:GetMyPermissions()
	if not e then
		error("Permission denied (os error 13)\n")
	end
	
	if not string.find(step, "*") then
		local nextFile = folder:GetChild(step)
		if not nextFile then
			error(`No such file or directory (os error 2)\n`)
		end
		
		FS:_multiAtPathStep(steps, ind + 1, nextFile, out)
	else
		local pattern = self:_convertStarMatch(step)
		for _, child in folder:GetChildren() do
			local name = (child :: FSObject.Class):GetName()
			if string.match(name, pattern) == name then
				FS:_multiAtPathStep(steps, ind + 1, child :: FSObject.Class, out)
			end
		end
	end	
end

function FS.MultiAtPath(self: Module, path: string, ctx: string?): {FSObject.Class}
	local steps = self:_pathAndCtxToSteps(path, ctx)
	local file: FSObject.Class = FSObject.ROOT_FOLDER
	
	local ret = {}
	self:_multiAtPathStep(steps, 1, file, ret)

	return ret
end

function FS.GetPathSeparator(self: Module): string
	return FSObject.PATH_SEPARATOR
end

function FS.PathJoin(self: Module, ...: string): string
	return table.concat({...}, self:GetPathSeparator())
end

function FS.Serialize(self: Module): {}
	return FSObject.GetSerialization()
end

return FS
