--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local HTTPService = game:GetService("HttpService")

-- MODULES
local FS = require(ReplicatedStorage.LaptopCode.MainCode.FileSystem)
local FSObject = require(ReplicatedStorage.LaptopCode.Classes.FSObject)
local ComputerFile = require(ReplicatedStorage.LaptopCode.Classes.File)
local Main = require(ReplicatedStorage.LaptopCode.MainCode.Main)
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil = require(ReplicatedStorage.Enums.Util)

-- CLASSES
local ParentClass = require(ReplicatedStorage.LaptopCode.Classes.WindowApplication)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Window = require(ReplicatedStorage.LaptopCode.Classes.Window)
local CommandEnvironment = require(ReplicatedStorage.LaptopCode.Classes.CommandEnvironment)

local MissionRadar = {}
MissionRadar.__index = MissionRadar
MissionRadar.Object = nil :: Class?
MissionRadar.Name = script.Name
MissionRadar.DisplayName = "Mission Radar"
MissionRadar.Icon = "rbxassetid://17309984423"
MissionRadar.OnTaskBar = true
MissionRadar.Opened = EventEmitter.new() :: EventEmitter.Class<>

setmetatable(MissionRadar, ParentClass)

-- TYPE DEF
export type MissionRadar = typeof(MissionRadar) & ParentClass.WindowApplication
export type Class = typeof(setmetatable({}::{

}, MissionRadar)) & ParentClass.Class

function MissionRadar.new(): Class
	local self = setmetatable({}, MissionRadar) :: Class
	self:_init()
	
	return self
end

function MissionRadar._init(self: Class)
	if MissionRadar.Object then
		error(`A {MissionRadar.Name} application already exists!`)
	end
	
	ParentClass._init(self, MissionRadar.Name)
	MissionRadar.Object = self
end

function MissionRadar.Install(): Class
	if MissionRadar.Object then
		error(`Cannot install, a {MissionRadar.Name} application already exists!`)
	end
	
	local usr = nil
	pcall(function()
		usr = FS:AtPath(FS:PathJoin("home","usr")) :: FSObject.FSFolder
	end)
	if usr and usr:GetType() == Enums.ComputerFSObjType.Folder  then
		local desktop = nil
		pcall(function()
			desktop = usr:GetChild("Desktop") :: FSObject.FSFolder?
		end)
		
		if desktop and desktop:GetType() == Enums.ComputerFSObjType.Folder then
			local s, e = pcall(function()
				FS:CreateFile(MissionRadar.DisplayName..".sc", desktop, 
					HTTPService:JSONEncode({
						Icon = MissionRadar.Icon,
						Cmd = `{MissionRadar.Name}`
					}),
					744
				)
			end)
			if not s then
				warn("Error in "..MissionRadar.Name.." installation:\n"..e)
			end
		end
		
		local s, e = pcall(function()
			FS:CreateFile("."..MissionRadar.DisplayName.."Config.json", usr, 
				HTTPService:JSONEncode({
					SelectedDifficulty = Enums.Difficulty.Rookie
				}),
				644
			)
		end)
		if not s then
			warn("Error in "..MissionRadar.Name.." installation:\n"..e)
		end
	end
	
	Main:SaveState()
	
	return MissionRadar.new()
end

function MissionRadar.ReadSelectedDifficulty(self: Class): Enums.Difficulty
	local usr = nil
	local contents = nil
	pcall(function()
		usr = FS:AtPath(FS:PathJoin("home","usr")) :: FSObject.FSFolder
	end)
	if usr and usr:GetType() == Enums.ComputerFSObjType.Folder  then
		local file = nil
		pcall(function()
			file = usr:GetChild("."..MissionRadar.DisplayName.."Config.json") :: ComputerFile.Class
		end)

		if file then
			pcall(function()
				contents = file:Read()
			end)
		end
	end
	
	if not contents then
		return Enums.Difficulty.Rookie
	end
	
	local result = nil
	pcall(function()
		result = HTTPService:JSONDecode(contents)
	end)
	
	if not result or typeof(result) ~= "table" then
		return Enums.Difficulty.Rookie
	end
	
	local difficulty = result.SelectedDifficulty
	if not difficulty or not EnumUtil.IsValid(Enums.Difficulty, difficulty) then
		return Enums.Difficulty.Rookie
	end
	
	return difficulty
end

function MissionRadar.WriteSelectedDifficulty(self: Class, difficulty: Enums.Difficulty)
	local usr = nil
	local contents = nil
	local file = nil
	pcall(function()
		usr = FS:AtPath(FS:PathJoin("home","usr")) :: FSObject.FSFolder
	end)
	if not usr or usr:GetType() ~= Enums.ComputerFSObjType.Folder  then
		return
	end
	pcall(function()
		file = usr:GetChild("."..MissionRadar.DisplayName.."Config.json") :: ComputerFile.Class
	end)
	if not file then
		pcall(function()
			FS:CreateFile("."..MissionRadar.DisplayName.."Config.json", usr, 
				HTTPService:JSONEncode({
					SelectedDifficulty = difficulty
				}),
				644
			)
		end)
		return
	end
	
	pcall(function()
		contents = HTTPService:JSONDecode(file:Read())
	end)
	if not contents or typeof(contents) ~= "table" then
		pcall(function()
			file:Write(HTTPService:JSONEncode({
				SelectedDifficulty = difficulty
			}))
		end)
		return
	end
	pcall(function()
		contents.SelectedDifficulty = difficulty
		file:Write(HTTPService:JSONEncode(contents))
	end)
end

function MissionRadar.Uninstall(self: Class)
	ParentClass.Uninstall(self)
	
	local usr = nil
	pcall(function()
		usr = FS:AtPath(FS:PathJoin("home","usr")) :: FSObject.FSFolder
	end)
	if usr then
		local desktop = nil
		pcall(function()
			desktop = usr:GetChild("Desktop") :: FSObject.FSFolder?
		end)

		if desktop and desktop:GetType() == Enums.ComputerFSObjType.Folder then
			local file = nil
			pcall(function()
				file = desktop:GetChild(MissionRadar.DisplayName..".sc")
			end)
			
			if file then
				pcall(function()
					file:Delete()
				end)
			end
		end
		
		local file = nil
		pcall(function()
			file = usr:GetChild("."..MissionRadar.DisplayName.."Config.json")
		end)

		if file then
			pcall(function()
				file:Delete()
			end)
		end
	end
end

function MissionRadar.GetIcon(self: Class): string
	return MissionRadar.Icon
end

function MissionRadar.Execute(self: Class, env: CommandEnvironment.Class, ...: string)
	ParentClass.Execute(self, env, ...)
	
	local window = self:OpenWindow()
	env:StdOut("\n")
	local killConn = env.interrupt:Connect(function()
		window:Kill()
	end)
	window.killed:Wait()
	killConn:Disconnect()
	env:StdOut("\n")
end

function MissionRadar.OpenWindow(self: Class): Window.Class
	local window = self:GetWindow()
	if window then
		window:Show()
		return window
	end
	
	MissionRadar.Opened:Fire()
	
	local window = Window.new(self, Vector2.new(840, 620), Vector2.new(225, 128), MissionRadar.DisplayName)
	window:AddChildren(unpack(script.UI:GetChildren()))
	self:SetWindow(window);
	window.killed:Once(function()
		for _, child in window:GetChildren() do
			child.Parent = script.UI
			local clone = child:Clone()
			window:AddChildren(clone)
		end
	end)
	return window
end

function MissionRadar.OnTaskbarPress(self: Class)
	local window = self:GetWindow()
	if window then
		if window:IsMinimized() then
			window:Show()
		else
			window:Minimize()
		end
	else
		self:OpenWindow()
	end
end

return MissionRadar