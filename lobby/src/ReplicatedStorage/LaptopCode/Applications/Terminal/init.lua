--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local HTTPService = game:GetService("HttpService")

-- MODULES
local FS = require(ReplicatedStorage.LaptopCode.MainCode.FileSystem)
local FSObject = require(ReplicatedStorage.LaptopCode.Classes.FSObject)
local ComputerFile = require(ReplicatedStorage.LaptopCode.Classes.File)
local Main = require(ReplicatedStorage.LaptopCode.MainCode.Main)
local CommandEnvironment = require(ReplicatedStorage.LaptopCode.Classes.CommandEnvironment)
local Enums = require(ReplicatedStorage.Enums)

-- CLASSES
local ParentClass = require(ReplicatedStorage.LaptopCode.Classes.MultiWindowApplication)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Window = require(script.TerminalWindow)

local Terminal = {}
Terminal.__index = Terminal
Terminal.Object = nil :: Class?
Terminal.Name = script.Name
Terminal.DisplayName = "Terminal"
Terminal.Icon = "rbxassetid://17899987818"
Terminal.OnTaskBar = true

setmetatable(Terminal, ParentClass)

-- TYPE DEF
export type Terminal = typeof(Terminal) & ParentClass.WindowApplication
export type Class = typeof(setmetatable({}::{

}, Terminal)) & ParentClass.Class

function Terminal.new(): Class
	local self = setmetatable({}, Terminal) :: Class
	self:_init()
	
	return self
end

function Terminal._init(self: Class)
	if Terminal.Object then
		error(`A {Terminal.Name} application already exists!`)
	end
	
	ParentClass._init(self, Terminal.Name)
end

function Terminal.Install(): Class
	if Terminal.Object then
		error(`Cannot install, a {Terminal.Name} application already exists!`)
	end
	
	Main:SaveState()
	
	return Terminal.new()
end

function Terminal.Uninstall(self: Class)
	error("Cannot uninstall terminal!")
end

function Terminal.GetIcon(self: Class): string
	return Terminal.Icon
end

function Terminal.Execute(self: Class, env: CommandEnvironment.Class, ...: string)
	ParentClass.Execute(self, env, ...)
	
	local window = self:OpenWindow()
	env:StdOut("\n")
	local killConn = env.interrupt:Connect(function(inp)
		if inp == nil then
			window:Kill()
		end
	end)
	window.killed:Wait()
	killConn:Disconnect()
	env:StdOut("\n")
end

function Terminal.OpenWindow(self: Class): Window.Class	
	local window = Window.new(self, Vector2.new(460, 320), Vector2.new(10, 10) + #self:GetWindows() * Vector2.new(40, 40), Terminal.DisplayName)
	self:AddWindow(window)
	return window
end

function Terminal.OnTaskbarPress(self: Class)
	local windows = self:GetWindows()
	if #windows == 0 then
		self:OpenWindow()
	else
		windows[#windows]:Show()
	end
end

return Terminal