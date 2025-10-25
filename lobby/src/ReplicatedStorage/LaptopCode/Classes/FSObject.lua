--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local HTTPService = game:GetService("HttpService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local Disk = require(ReplicatedStorage.LaptopCode.MainCode.Disk)

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

local FSObject = {}
FSObject.__index = FSObject
FSObject.PATH_SEPARATOR = "/"
FSObject.BASE_CONSUMPTION = 20

local Folder = {}
Folder.__index = Folder
Folder.DISKSPACE_OVERHEAD = 5

setmetatable(FSObject, ParentClass)
setmetatable(Folder, FSObject)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_folder: FSFolder?,
	_data: {any},
	_consumedSpace: number
}, FSObject)) & ParentClass.Class
export type FSFolder = typeof(setmetatable({}::{
	_children: {[string]: Class},
	childrenChanged: EventEmitter.Class<>
}, Folder)) & Class

function FSObject.ValidName(name: string)
	local failChar = name:match("[^%w%(%)%. _-]")
	
	if failChar then
		error(`Invalid character in name "{name}": {failChar}`)
	end

	if name == "" or name == "." or name == ".." then
		error(`Invalid file name, cannot be "{name}" (reserved)`)
	end
end

function FSObject.new(objType: Enums.ComputerFSObjType, name: string, permissions: number, folder: FSFolder, rootOwner: boolean?): Class
	error(`Attempt to create object of abstract class {script.Name}.`)
end

function FSObject._init(self: Class, objType: Enums.ComputerFSObjType, name: string, permissions: number, folder: FSFolder?, rootOwner: boolean?, ignorePerms: boolean?)
	FSObject.ValidName(name)
	
	if not FSObject.AreValidPermissions(permissions) then
		error("Invalid permissions, got: "..permissions)
	end
	
	if not ignorePerms and folder then
		local r,w,e = folder:GetMyPermissions()

		if not w or not e then
			error("Permission denied")
		end
	end
	
	ParentClass._init(self)
	
	local consumption = FSObject.BASE_CONSUMPTION + string.len(name)
	self._consumedSpace = (self._consumedSpace or 0) + consumption
	Disk:Use(self._consumedSpace)
	
	self._folder = folder
	self._data = {objType, name, permissions, rootOwner or false}
	
	if folder then
		folder:_registerChild(self)
	end
end

function FSObject.Delete(self: Class, ignorePerms: boolean?)
	if self == FSObject.ROOT_FOLDER then
		error("Cannot delete the root folder")
	end
	
	local parent = self:GetFolder()
	if not ignorePerms and parent then
		local r,w,e = parent:GetMyPermissions()

		if not w or not e then
			error("Permission denied")
		end
	end
	
	if not parent then
		return
	end
	
	parent:_unregisterChild(self)
	self._folder = nil
	
	Disk:Free(self._consumedSpace)
	self._consumedSpace = 0
end

function FSObject.GetPermissions(self: Class): number
	return self._data[3]
end

function FSObject.AreValidPermissions(permissions: number): boolean
	if typeof(permissions) ~= "number" then
		return false
	end
	
	if permissions > 777 or permissions < 0 or permissions % 1 ~= 0 then
		return false
	end
	
	if permissions % 10 > 7 or (math.floor(permissions/10)%10 > 7) or (math.floor(permissions/100) > 7) then
		return false
	end
	
	return true
end

function FSObject.SetPermissions(self: Class, permissions: number)
	if not FSObject.AreValidPermissions(permissions)  then
		error("Invalid permissions\n")
	end
	
	if self:IsRootOwner() then
		error("Operation not permitted\n")
	end
	
	self._data[3] = permissions
end

function FSObject.GetType(self: Class): Enums.ComputerFSObjType
	return self._data[1]
end

function FSObject.IsRootOwner(self: Class): boolean
	return self._data[4]
end

function FSObject.GetIcon(self: Class): string
	return ""
end

function Folder.GetIcon(self: FSFolder): string
	return "rbxassetid://17334060286"
end

function FSObject.IsHidden(self: Class): boolean
	return self:GetName():sub(1, 1) == "."
end

function FSObject.CreateFolder(name: string, permissions: number, parentFolder: FSFolder, rootOwner: boolean?, ignorePerms: boolean?): FSFolder
	local self = setmetatable({}, Folder) :: FSFolder
	self:_init(name, permissions, parentFolder, rootOwner, ignorePerms)
	
	return self
end

function FSObject.GetFolder(self: Class): FSFolder?
	return self._folder
end

function FSObject.Move(self: Class, newFolder: FSFolder)
	if self == FSObject.ROOT_FOLDER then
		error("Cannot move the root folder\n")
	end
	
	local oldFolder = self:GetFolder()
	if not oldFolder then
		error("Cannot move deleted FSObject\n")
	end
	
	local w, r, e = oldFolder:GetMyPermissions()
	if not w or not e then
		error("Permission denied\n")
	end
	
	w, r, e = newFolder:GetMyPermissions()
	if not w or not e then
		error("Permission denied\n")
	end
	
	newFolder:_registerChild(self)
	self._folder = newFolder
	oldFolder:_unregisterChild(self)
end

function FSObject.GetName(self: Class): string
	return self._data[2]
end

function FSObject.Rename(self: Class, name: string)
	if self == FSObject.ROOT_FOLDER then
		error("Cannot rename the root folder\n")
	end
	
	if not self._folder then
		error("Cannot rename a deleted FSObject\n")
	end
	
	
	local r,w,e = self._folder:GetMyPermissions()
	
	if not w then
		error("Permission denied\n")
	end
	
	FSObject.ValidName(name)
	
	local oldName = self._data[2]
	
	local lengthChange = name:len() - oldName:len()
	Disk:Adjust(lengthChange)
	self._consumedSpace += lengthChange
	
	self._data[2] = name
	self._folder:_childRenamed(self, oldName, name)
end

function FSObject.GetSize(self: Class, r: boolean?)
	return self._consumedSpace
end

function Folder._init(self: FSFolder, name: string, permissions: number, parentFolder: FSFolder?, rootOwner: boolean?, ignorePerms: boolean?)
	self._consumedSpace = Folder.DISKSPACE_OVERHEAD
	
	FSObject._init(self, Enums.ComputerFSObjType.Folder, name, permissions, parentFolder, rootOwner, ignorePerms)
	
	self._data[5] = {}
	self._children = {}
	self.childrenChanged = EventEmitter.new()
end

function Folder.GetSize(self: FSFolder, r: boolean?)
	local children = 0
	if r then
		for _, child in self._children do
			children += (child :: Class):GetSize()
		end
	end
	return FSObject.GetSize(self, r) + children
end

function FSObject.GetPath(self: Class): string
	if self == FSObject.ROOT_FOLDER then
		return ""
	end

	if not self._folder then
		return `<DELETED>{FSObject.PATH_SEPARATOR}{self:GetName()}`
	end

	return `{self._folder:GetPath()}{self:GetName()}`
end

function Folder.GetPath(self: FSFolder): string
	return FSObject.GetPath(self)..FSObject.PATH_SEPARATOR
end

function Folder._registerChild(self: FSFolder, child: Class)
	local name = child:GetName()
	
	if self._children[name] == child then
		return
	end
	
	if self._children[name] then
		error(`Cannot add to folder {self:GetPath()}, '{name}' already exists\n`) -- you silly linter shut your trap
	end
	
	local p: Class? = self
	while p do
		if p == child then
			error(`Cannot move '{name}' to a subdirectory of itself\n`)
		end
		p = p._folder
	end
	
	self._children[name] = child
	table.insert(self._data[5], child._data)
	self.childrenChanged:Fire()
end

function Folder._unregisterChild(self: FSFolder, child: Class)
	local name = child:GetName()
	
	if self._children[name] ~= child then
		return
	end
	
	self._children[name] = child
	
	local ind = table.find(self._data[5], child._data)
	if ind then
		table.remove(self._data[5], ind)
		self.childrenChanged:Fire()
	end
end

function Folder._childRenamed(self: FSFolder, child: Class, oldName: string, newName: string)
	if oldName == newName then
		return
	end
	
	if self._children[oldName] ~= child then
		return
	end
	
	if self._children[newName] then
		error(`Cannot rename, '{newName}' already exists.\n`) -- see the previous comment
	end
	
	self._children[oldName] = nil
	self._children[newName] = child
	self.childrenChanged:Fire()
end

function Folder.GetChild(self: FSFolder, childName: string): Class?
	local r,w,e = self:GetMyPermissions()

	if not r then
		error("Permission denied\n")
	end
	
	if childName == ".." then
		return self:GetFolder() or self
	elseif childName == "." then
		return self
	end
	
	return self._children[childName]
end

function Folder.GetChildren(self: FSFolder): {Class}
	local r,w,e = self:GetMyPermissions()

	if not r then
		error("Permission denied")
	end
	
	local children = {}
	
	for name, child in pairs(self._children) do
		table.insert(children, child)
	end
	
	return children
end

function Folder.Delete(self: FSFolder)
	for _, child in self._children do
		child:Delete(true)
	end
	
	self.childrenChanged:Destroy()
	
	FSObject.Delete(self)
end

function FSObject.GetSerialization(): {}
	return FSObject.ROOT_FOLDER._data[5]
end

function FSObject.GetMyPermissions(self: Class): (boolean, boolean, boolean)
	local raw = math.floor(self:GetPermissions()/100)
	if self:IsRootOwner() then
		raw = self:GetPermissions()%10
	end
	return math.floor(raw/4)%2 == 1, math.floor(raw/2)%2 == 1, raw%2 == 1
end

local RootFolder = setmetatable({}, Folder) :: FSFolder
RootFolder:_init(".ROOT", 755, nil, true)

FSObject.ROOT_FOLDER = RootFolder

return FSObject