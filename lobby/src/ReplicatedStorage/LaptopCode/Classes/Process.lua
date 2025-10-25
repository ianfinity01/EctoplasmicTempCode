--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Application = require(ReplicatedStorage.LaptopCode.Classes.ApplicationBase)

local Process = {}
Process.__index = Process
Process.Processes = {}
Process.ProcessesChanged = EventEmitter.new() :: EventEmitter.Class<>
Process._currentId = 0

setmetatable(Process, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_id: number,
	killed: EventEmitter.Class<>,
	isKilled: boolean,
	_application: Application.Class?
}, Process)) & ParentClass.Class

function Process.new(application: Application.Class?): Class
	local self = setmetatable({}, Process) :: Class
	self:_init(application)

	return self
end

function Process._init(self: Class, application: Application.Class?)
	ParentClass._init(self)
	
	self.isKilled = false
	self.killed = EventEmitter.new()
	self._application = application
	self._id = Process._currentId
	Process._currentId += 1
	
	Process.Processes[self._id] = self
	Process.ProcessesChanged:Fire()
end

function Process.GetApplication(self: Class)
	return self._application
end

function Process.GetPID(self: Class)
	return self._id
end

function Process.Kill(self: Class)
	if Process.Processes[self._id] == self then
		Process.Processes[self._id] = nil
		Process.ProcessesChanged:Fire()
	end
	
	self.isKilled = true
	self.killed:Emit()
	self.killed:Destroy()
end

function Process.GetProcess(id: number): Class?
	return Process.Processes[id]
end

return Process