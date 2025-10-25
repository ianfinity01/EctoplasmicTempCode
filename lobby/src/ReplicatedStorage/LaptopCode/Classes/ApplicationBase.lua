--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local CommandEnvironment = require(ReplicatedStorage.LaptopCode.Classes.CommandEnvironment)

local Application = {}
Application.__index = Application
Application.Applications = {}
Application.ApplicationsChanged = EventEmitter.new() :: EventEmitter.Class<>
Application.OnTaskBar = false
Application.PriorityTaskbar = false

setmetatable(Application, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_name: string,
	renamed: EventEmitter.Class<string, string>,
	_taskbarIcon: TaskbarIcon
}, Application)) & ParentClass.Class
export type Application = typeof(Application)
export type TaskbarIcon = typeof(ReplicatedStorage.LaptopCode.MainCode.Main.TaskbarIcon)

function Application.new(): Class
	error(`Attempt to create object of abstract class {script.Name}.`)
end

function Application._init(self: Class, name: string)
	ParentClass._init(self)
	
	if Application.Applications[name] then
		error(`An application already exists with the name {name}!`)
	end
	
	self.renamed = EventEmitter.new()
	self._name = name
	
	Application.Applications[name] = self
	Application.ApplicationsChanged:Emit()
end

function Application.GetName(self: Class): string
	return self._name
end

function Application.Rename(self: Class, newName: string)
	if self._name == newName then
		return
	end
	
	if Application.Applications[self._name] ~= self then
		error(`Cannot rename an application that has been uninstalled.`)
	end
	
	if Application.Applications[newName] then
		error(`Cannot rename, an application already exists with the name {newName}!`)
	end
	
	local oldName = self._name
	self._name = newName
	
	Application.Applications[oldName] = nil
	Application.Applications[newName] = self

	self.renamed:Emit(newName, oldName)
	Application.ApplicationsChanged:Emit()
end

function Application.GetIcon(self: Class): string
	return ""
end

function Application.Install(): Class
	error(`Cannot install abstract application {script.Name}`)
end

function Application.Uninstall(self: Class)
	if Application.Applications[self._name] ~= self then
		return
	end
	
	Application.Applications[self._name] = nil
	self.renamed:Destroy()
	Application.ApplicationsChanged:Emit()
end

function Application.SetTaskbarIcon(self: Class, icon: TaskbarIcon?)
	self._taskbarIcon = icon
end

function Application.GetTaskbarIcon(self: Class): TaskbarIcon?
	return self._taskbarIcon
end

function Application.Execute(self: Class, env: CommandEnvironment.Class, ...: string)
	
end

function Application.OnTaskbarPress(self: Class)
	
end

return Application