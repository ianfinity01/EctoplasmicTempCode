--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local FS = require(ReplicatedStorage.LaptopCode.MainCode.FileSystem)
local BaseCommand = require(ReplicatedStorage.LaptopCode.MainCode.BaseCommand)
local SplitCommand = require(script.Parent.SplitCommand)

-- CLASSES
local FSObject = require(ReplicatedStorage.LaptopCode.Classes.FSObject)
local ComputerFile = require(ReplicatedStorage.LaptopCode.Classes.File)
local Window = require(ReplicatedStorage.LaptopCode.Classes.Window)
local Application = require(ReplicatedStorage.LaptopCode.Classes.ApplicationBase)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Process = require(ReplicatedStorage.LaptopCode.Classes.Process)
local CommandEnvironment = require(ReplicatedStorage.LaptopCode.Classes.CommandEnvironment)

function ExecuteCommands(self: {[string]: any}, env: CommandEnvironment.Class, cmds: {SplitCommand.singleCmd} | string, bgRun: boolean?): (boolean, string)
	if typeof(cmds) == "string" then
		return false, cmds.."\n"
	end
	
	if bgRun then
		local newEnv = CommandEnvironment.new(env.path)
		newEnv:SetReadFromFile(true)
		
		task.spawn(function()
			ExecuteCommands(self, newEnv, cmds, false)
			newEnv:Destroy()
		end)
		
		return true, ""
	end

	local success = false
	local lastOut = nil
	local lastErr = nil
	
	local originalReadFromFile = env:IsReadingFromFile()
	
	local continueCoro
	local execCoro
	local cmdComplete = false
	local cmdInterrupted = false
	local interruptConn = env.interrupt:Connect(function()
		cmdInterrupted = true
		cmdComplete = true
		if continueCoro and execCoro then
			coroutine.close(execCoro)
			coroutine.resume(continueCoro, false, "")
		end
	end)

	local function finish(cmd: SplitCommand.singleCmd)
		lastOut = env:GetStdOut()
		lastErr = env:GetStdErr()
		if cmd.stdOutFile then
			local file = FS:AtPath(cmd.stdOutFile, env.path, Enums.ComputerFSObjType.File) :: ComputerFile.Class
			if file:GetType() ~= Enums.ComputerFSObjType.File then
				error(`{file:GetName()} is a directory`)
			end
			if cmd.outConcat then
				file:Append(lastOut)
			else
				file:Write(lastOut)
			end
			lastOut = ""
		end
		if cmd.stdErrFile then
			local file = FS:AtPath(cmd.stdErrFile, env.path, Enums.ComputerFSObjType.File) :: ComputerFile.Class
			if file:GetType() ~= Enums.ComputerFSObjType.File then
				error(`{file:GetName()} is a directory`)
			end
			if cmd.outConcat then
				file:Append(lastErr)
			else
				file:Write(lastErr)
			end
			lastErr = ""
		end
	end


	local cmdInd = 0
	for _, cmd in cmds do
		if cmdInterrupted then continue end
		
		cmdInd += 1
		env:ClearFileInput()
		env:Configure(cmdInd == #cmds and not cmd.stdOutFile, not cmd.stdErrFile, cmd.redirect)
		env:ClearOutput()

		if lastOut then
			env:SetReadFromFile(true)
			env:SetFileInput(lastOut)
		end

		if cmd.readFrom then
			env:SetReadFromFile(true)
			
			local file = FS:AtPath(cmd.readFrom, env.path) :: ComputerFile.Class
			if file:GetType() ~= Enums.ComputerFSObjType.File then
				error(`{file:GetName()} is a directory`)
			end
			
			env:SetFileInput(file:Read())
		end

		local cmdName = table.remove(cmd.sections, 1)
		if not cmdName then
			success = true
			finish(cmd)
			continue
		end

		local target: any
		if self._commands[cmdName] then
			target = self._commands[cmdName]
		elseif Application.Applications[cmdName] then
			target = Application.Applications[cmdName]
		end

		if not target then
			local err = `{cmdName}: command not found\n`
			env:StdErr(err)
			success = false
			finish(cmd)
			continue
		end

		continueCoro = coroutine.running()
		cmdComplete = false
		local s, e
		execCoro = coroutine.create(function()
			s, e = pcall(function()
				target:Execute(env, unpack(cmd.sections))
			end)
			cmdComplete = true
			coroutine.resume(continueCoro, s, e)
		end)
		coroutine.resume(execCoro)
		if not cmdComplete then
			s, e = coroutine.yield()
		end
		
		if cmdInterrupted then
			success = false
			break
		end

		if s then
			success = true
		else
			env:StdErr(e)
			success = false
		end
		finish(cmd)
	end

	env:ResetConfiguration()
	env:ClearFileInput()
	env:ClearOutput()
	env:SetReadFromFile(originalReadFromFile)

	interruptConn:Disconnect()
	
	if success then
		return true, lastOut
	else
		return false, lastErr
	end
end

return function(self: {[string]: any}, command: string, env: CommandEnvironment.Class): (boolean, string)
	local cmds, bgRun = SplitCommand(command)
	local success, res
	local s, e = pcall(function()
		success, res = ExecuteCommands(self, env, cmds, bgRun)
	end)
	if not s then
		return false, e
	end
	return success, res
end