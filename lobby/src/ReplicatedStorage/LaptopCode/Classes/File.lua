--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local HTTPService = game:GetService("HttpService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local Disk = require(ReplicatedStorage.LaptopCode.MainCode.Disk)

-- CLASSES
local FSObject = require(ReplicatedStorage.LaptopCode.Classes.FSObject)

local ComputerFile = {}
ComputerFile.__index = ComputerFile
ComputerFile.DISKSPACE_OVERHEAD = 2

setmetatable(ComputerFile, FSObject)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
}, ComputerFile)) & FSObject.Class

function ComputerFile.new(name: string, permissions: number, folder: FSObject.FSFolder, data: string, rootOwner: boolean?): Class
	local self = setmetatable({}, ComputerFile) :: Class
	self:_init(name, permissions, folder, data, rootOwner)

	return self
end

function ComputerFile._init(self: Class, name: string, permissions: number, folder: FSObject.FSFolder, data: string, rootOwner: boolean?)
	self._consumedSpace = ComputerFile.DISKSPACE_OVERHEAD + string.len(data)
	
	FSObject._init(self, Enums.ComputerFSObjType.File, name, permissions, folder, rootOwner)
	
	self._data[5] = data
end

function ComputerFile.Read(self: Class): string
	local r, w, e = self:GetMyPermissions()
	if not r then
		error("Permission denied")
	end
	
	return self._data[5]
end

function ComputerFile.Write(self: Class, data: string)
	if not self._folder then
		error("Cannot write to deleted file")
	end
	
	local r, w, e = self:GetMyPermissions()
	if not w then
		error("Permission denied")
	end
	
	local lengthChange = data:len() - self._data[5]:len()
	Disk:Adjust(lengthChange)
	
	self._consumedSpace += lengthChange
	
	self._data[5] = data
end

function ComputerFile.Append(self: Class, data: string)
	if not self._folder then
		error("Cannot write to deleted file")
	end
	
	local r, w, e = self:GetMyPermissions()
	if not w then
		error("Permission denied")
	end
	
	Disk:Adjust(data:len())
	
	self._consumedSpace += data:len()
	self._data[5] ..= data
end

function ComputerFile.GetIcon(self: Class): string
	local ext = self:GetExtension()
	
	if ext == "sc" then
		local data
		pcall(function()
			data = HTTPService:JSONDecode(self:Read())
		end)
		return typeof(data) == "table" and data.Icon or ""
	elseif ext == "txt" then
		return "rbxassetid://17333122770"
	elseif ext == "zip" or ext == "gz" then
		return "rbxassetid://17334054730"
	end
	
	return "rbxassetid://17333122598"
end

function ComputerFile.GetExtension(self: Class): string?
	local name = self:GetName()
	for i = string.len(name), 2, -1 do
		local char = string.sub(name, i, i)
		if char == "." then
			return string.sub(name, i + 1)
		end
	end
	
	return nil
end

function ComputerFile.Delete(self: Class)
	FSObject.Delete(self)
end

return ComputerFile