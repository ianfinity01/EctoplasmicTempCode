--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ParentClass = require(ReplicatedStorage.BaseClass)

local Sequence = {}
Sequence.__index = Sequence
setmetatable(Sequence, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	stageInd: number,
	stages: {Stage},
	_cancelCallback: (Class) -> ()?,
	_currentCoroutine: thread?,
	stopped: EventEmitter.Class<...any>,
	_cancelParams: {}?,
	running: boolean,
}, Sequence)) & ParentClass.Class

export type Stage = {
	Exec: (Stage, Class, ...any) -> (),
	Cancel: (Stage, Class, ...any) -> ()
} & {[string]: any}


--[[
Sequences are used to handle multistage scripted animations or other delayed actions that may need to be canceled at any point.
Used to help handle cancelation of actions to prevent unexpected behavior.
]]
function Sequence.new(stages: {Stage}, cancel: (Class) -> ()?): Class
	local self = setmetatable({}, Sequence) :: Class
	self:_init(stages, cancel)

	return self
end

function Sequence._init(self: Class, stages: {Stage}, cancel: (Class) -> ()?)
	ParentClass._init(self)

	if #stages == 0 then
		error("Number of stages in a sequence cannot be 0.")
	end

	self.stageInd = 1
	self.stages = stages
	self.running = false
	self._cancelCallback = cancel
	self.stopped = EventEmitter.new()
end

function Sequence.Run(self: Class)
	if not self.running then
		self.stageInd = 1
		self.running = true
		self:_execStage()
	end
end

function Sequence._progressStage(self: Class)
	if not self.running then
		return
	end

	self.stageInd += 1
	self._currentCoroutine = nil

	if #self.stages < self.stageInd then
		self.running = false
		self.stopped:Fire(false)
		self:_cleanUp()
		return
	end

	self:_execStage()
end

function Sequence._execStage(self: Class)
	local thread = coroutine.create(function()
		local s, m = pcall(function() 
			self.stages[self.stageInd]:Exec(self)
		end)
		
		if not s then
			if self._cancelParams then -- this was an error to end the thread
				self:_cancel(unpack(self._cancelParams))
			else
				-- this was a error due to the function that was executed, so it should still error
				error(m)
			end
		end

		self:_progressStage()
	end)
	self._currentCoroutine = thread
	coroutine.resume(thread)
end

--[[
Stops the sequence at its current stage and runs the appropriate cancel functions.
]]
function Sequence.Cancel(self: Class, ...: any)
	if not self._currentCoroutine or not self.running then
		self:_cleanUp()
		return
	end
	
	if coroutine.running() == self._currentCoroutine then
		self._cancelParams = {...}
		error	("Canceled")
	end

	-- will error if called within the coroutine
	coroutine.close(self._currentCoroutine)

	self:_cancel(...)
end

function Sequence._cancel(self: Class, ...: any)
	if not self._currentCoroutine or not self.running then
		self:_cleanUp()
		return
	end

	self.running = false
	self._currentCoroutine = nil

	self.stages[self.stageInd]:Cancel(self, ...)
	self:_runCancelCallback()
	self.stopped:Fire(true, ...)
	self:_cleanUp()
end

function Sequence._runCancelCallback(self: Class, ...: any)
	if self._cancelCallback then
		local s, e = pcall(function(...)
			self._cancelCallback(self, ...)
		end, ...)
		if not s then
			warn	("Error while executing cancel callback of sequence:\n"..e)
		end
	end
end

function Sequence._cleanUp(self: Class)
	self.stopped:Destroy()
end

return Sequence