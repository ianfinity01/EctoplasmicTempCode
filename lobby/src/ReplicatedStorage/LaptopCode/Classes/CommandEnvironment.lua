--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

local Environment = {}
Environment.__index = Environment

setmetatable(Environment, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	path: string,
	_input: string,
	_fileInput: string,
	_output: string,
	_err: string,
	inputChanged: EventEmitter.Class<>,
	outputAdded: EventEmitter.Class<string, boolean>,
	terminalOutputAdded: EventEmitter.Class<string, boolean>,
	interrupt: EventEmitter.Class<>,
	clearTerminal: EventEmitter.Class<>,
	_useFileInput: boolean,
	_redirectErrToOut: boolean,
	_sendOutToTerminal: boolean,
	_sendErrToTerminal: boolean,
	_vars: {[string]: string}
}, Environment)) & ParentClass.Class

function Environment.new(path: string): Class
	local self = setmetatable({}, Environment) :: Class
	self:_init(path)
	
	return self
end

function Environment._init(self: Class, path: string)
	ParentClass._init(self)
	
	self._vars = {}
	self._useFileInput = false
	self.interrupt = EventEmitter.new()
	self.path = path
	self._input = ""
	self._fileInput = ""
	self._output = ""
	self._err = ""
	self:ResetConfiguration()
	self.inputChanged = EventEmitter.new()
	self.clearTerminal = EventEmitter.new()
	self.outputAdded = EventEmitter.new()
	self.terminalOutputAdded = EventEmitter.new()
end

function Environment.ResetConfiguration(self: Class)
	self._redirectErrToOut = false
	self._sendErrToTerminal = true
	self._sendOutToTerminal = true
end

function Environment.Configure(self: Class, out: boolean, err: boolean, redirect: boolean)
	self._redirectErrToOut = redirect
	self._sendErrToTerminal = err
	self._sendOutToTerminal = out
end

function Environment.StdOut(self: Class, out: string)
	if out == "" then
		return
	end
	
	self._output ..= out
	self.outputAdded:Fire(out, false)
	if self._sendOutToTerminal then
		self.terminalOutputAdded:Fire(out, true)
	end
end

function Environment.StdErr(self: Class, err: string)
	if err == "" then
		return
	end
	
	if self._redirectErrToOut then
		self:StdOut(err)
	else
		self._err ..= err
		self.outputAdded:Fire(err, true)
		if self._sendErrToTerminal then
			self.terminalOutputAdded:Fire(err, true)
		end
	end
end

function Environment.GetVariable(self: Class, name: string): string
	return self._vars[name] or ""
end

function Environment.SetVariable(self: Class, name: string, value: string)
	self._vars[name] = value
end

function Environment.ClearOutput(self: Class)
	self._output = ""
	self._err = ""
end

function Environment.ClearFileInput(self: Class)
	self._fileInput = ""
end

--function Environment.SetOutput(self: Class, out: string)
--	self._output = out
--	self.outputChanged:Fire(out)
--end

function Environment.GetStdOut(self: Class): string
	return self._output
end

function Environment.GetStdErr(self: Class): string
	return self._err
end

function Environment.GetFullOut(self: Class): string
	return self._err..self._output
end

--function Environment.ClearOutput(self: Class)
--	self._output = ""
--	self.outputChanged:Fire("")
--end

function Environment.ProvideInput(self: Class, input: string)
	self._input ..= input
	self.inputChanged:Fire()
end

function Environment.SetFileInput(self: Class, input: string)
	self._fileInput = input
	self.inputChanged:Fire()
end

function Environment.ClearInput(self: Class)
	self._input = ""
	self._fileInput = ""
end

function Environment.ClearTerminal(self: Class)
	self.clearTerminal:Fire()
end

function Environment.ReadInput(self: Class, stop: string?): string?
	if self:EOF() then
		return nil
	end
	local file = self._useFileInput
	while self._input == "" and not file do
		self.inputChanged:Wait()
	end
	
	local input
	if file then
		local finish = string.find(self._fileInput, stop or "\n") or self._fileInput:len()
		input = self._fileInput:sub(1, finish)
		self._fileInput = self._fileInput:sub(finish + 1)
	else
		local finish = string.find(self._input, stop or "\n") or self._input:len()
		input = self._input:sub(1, finish)
		self._input = self._input:sub(finish + 1)
	end
	return input
end

function Environment.ReadUserInput(self: Class, stop: string?): string
	while self._input == "" do
		self.inputChanged:Wait()
	end

	local finish = string.find(self._input, stop or "\n") or self._input:len()
	local input = self._input:sub(1, finish)
	self._input = self._input:sub(finish + 1)
	
	return input
end

function Environment.EOF(self: Class): boolean
	return self._useFileInput and self._fileInput == ""
end

function Environment.Interrupt(self: Class)
	self.interrupt:Fire()
end

function Environment.Destroy(self: Class)
	if self.interrupt:IsDestroyed() then
		return
	end
	self.interrupt:Fire()
	self.clearTerminal:Destroy()
	self.outputAdded:Destroy()
	self.terminalOutputAdded:Destroy()
	self.inputChanged:Destroy()
	self.interrupt:Destroy()
end

function Environment.IsReadingFromFile(self: Class): boolean
	return self._useFileInput
end

function Environment.SetReadFromFile(self: Class, file: boolean)
	self._useFileInput = file
end

return Environment