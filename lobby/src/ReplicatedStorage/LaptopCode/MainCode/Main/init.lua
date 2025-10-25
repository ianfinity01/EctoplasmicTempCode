--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HTTPService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local FS = require(ReplicatedStorage.LaptopCode.MainCode.FileSystem)
local Knit = require(ReplicatedStorage.Packages.Knit)
local BaseCommand = require(ReplicatedStorage.LaptopCode.MainCode.BaseCommand)

-- DATA
local DefaultState = require(ReplicatedStorage.Data.DefaultFiles)
local DefaultApps = require(ReplicatedStorage.Data.DefaultApps)

-- CONTROLLERS
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)
local SurfaceGuiController = require(ReplicatedStorage.Controllers.SurfaceGuiController)

-- CLASSES
local FSObject = require(ReplicatedStorage.LaptopCode.Classes.FSObject)
local ComputerFile = require(ReplicatedStorage.LaptopCode.Classes.File)
local Settings = require(ReplicatedStorage.Classes.Data.Settings)
local Window = require(ReplicatedStorage.LaptopCode.Classes.Window)
local Application = require(ReplicatedStorage.LaptopCode.Classes.ApplicationBase)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Process = require(ReplicatedStorage.LaptopCode.Classes.Process)
local CommandEnvironment = require(ReplicatedStorage.LaptopCode.Classes.CommandEnvironment)

-- CONSTANTS
local player = Players.LocalPlayer
local playerGui = player.PlayerGui
local gui = playerGui.Laptop
local desktopIconF = gui.Main.DesktopIcons
local DesktopRowTemplate = script.DesktopRow
local DesktopIconTemplate = script.DesktopIcon
local ErrorWindowContentsTemplate = script.ErrorWindow
local TaskbarIconTemplate = script.TaskbarIcon

local Laptop = {}
Laptop.HomeFolder = nil :: FSObject.FSFolder?
Laptop._homeConn = nil :: RBXScriptConnection?
Laptop.UserFolder = nil :: FSObject.FSFolder?
Laptop._userConn = nil :: RBXScriptConnection?
Laptop.DesktopFolder = nil :: FSObject.FSFolder?
Laptop._desktopConn = nil :: RBXScriptConnection?
Laptop._saveClock = nil :: RBXScriptConnection?
Laptop._saveTimer = 0
Laptop._iconObjs = {} :: {[DesktopIcon]: FSObject.Class}
Laptop._objIcons = {} :: {[FSObject.Class]: DesktopIcon}
Laptop._desktopRows = {} :: {DesktopRow}
Laptop._iconConns = {} :: {[DesktopIcon]: RBXScriptConnection}
Laptop._taskbarApplications = {} :: {[Application.TaskbarIcon]: Application.Class}
Laptop._taskbarConns = {} :: {[Application.TaskbarIcon]: RBXScriptConnection}
Laptop._commands = {} :: {[string]: BaseCommand.Command}

Laptop.Config = {
	SaveInteraval = 5,
	ErrorWindowSize = Vector2.new(300, 120)
}


function Laptop.Start(self: Module)
	self._settings = SettingsController:GetSettings()
	local rawState = self._settings:Get(Enums.SettingsKey.LaptopFiles)
	local osState = nil
	
	pcall(function()
		osState = HTTPService:JSONDecode(rawState)
	end)
	
	if not osState or typeof(osState) ~= "table" then
		osState = DefaultState
	end
	
	for _, folder in osState do
		FS:Load(folder)
	end
	
	for _, command in ReplicatedStorage.LaptopCode.Commands:GetDescendants() do
		if command:IsA("ModuleScript") then
			local mod = require(command) :: BaseCommand.Command
			self._commands[mod.Name] = mod
		end
	end
	
	local installedApps = self._settings:Get(Enums.SettingsKey.InstalledApps)
	local registeredApps = self._settings:Get(Enums.SettingsKey.RegisteredApps) or {}
	
	if installedApps then
		for _, app in installedApps do
			local module = require(ReplicatedStorage.LaptopCode.Applications:FindFirstChild(app)) :: Application.Class
			module.new()
		end
	else
		installedApps = {}
	end
	
	for _, app in DefaultApps do
		if table.find(registeredApps, app) then
			continue
		end
		table.insert(registeredApps, app)
		if table.find(installedApps, app) then
			continue
		end
		local appMod = ReplicatedStorage.LaptopCode.Applications:FindFirstChild(app)
		if not appMod then
			continue
		end
		local module = require(appMod) :: Application.Application
		module.Install()
		table.insert(installedApps, app)
	end
	
	self._settings:Set(Enums.SettingsKey.InstalledApps, installedApps)
	
	RunService.RenderStepped:Connect(function(dt)
		gui.Main.Wallpaper.Clock.Date.Text = `{os.date("%A")}, {os.date("%B")} {os.date("%d")}, {os.date("%Y")}`
		gui.Main.Wallpaper.Clock.Time.Text = `{os.date("%I")}:{os.date("%M")} {os.date("%p")}`
	end)
	
	FSObject.ROOT_FOLDER.childrenChanged:Connect(function()
		self:_rootChanged()
	end)
	self:_rootChanged()
	
	Window.WindowsChanged:Connect(function()
		self:UpdateTaskbar()
	end)
	
	Application.ApplicationsChanged:Connect(function()
		local apps = {}
		for _, app in Application.Applications do
			table.insert(apps, (app :: Application.Class):GetName())
		end
		self._settings:Set(Enums.SettingsKey.InstalledApps, apps)
		self:UpdateTaskbar()
	end)
	self:UpdateTaskbar()
	
	self:SaveState()
end

function Laptop.Opened(self: Module)
	if self._saveClock then
		self._saveClock:Disconnect()
		self._saveClock = nil
	end
	
	self._saveTimer = 0
	self._saveClock = RunService.RenderStepped:Connect(function(dt)
		self._saveTimer += dt
		if self._saveTimer >= self.Config.SaveInteraval then
			self._saveTimer = 0
			self:SaveState()
		end
	end)
end

function Laptop.SaveState(self: Module)
	self._settings:Set(Enums.SettingsKey.LaptopFiles, HTTPService:JSONEncode(FS:Serialize()))
end

function Laptop.Closed(self: Module)
	if self._saveClock then
		self._saveClock:Disconnect()
		self._saveClock = nil
	end
	
	self:SaveState()
end

function Laptop.OpenFile(self: Module, file: ComputerFile.Class)

end

local execCommand = require(script.ExecuteCommand)
function Laptop.ExecuteCommand(self: Module, command: string, env: CommandEnvironment.Class): (boolean, string)	
	return execCommand(self, command, env)
end

function Laptop.ErrorPopup(self: Module, err: string): Window.Class
	local window = Window.new(nil, Laptop.Config.ErrorWindowSize, nil, "Error")
	local contents = ErrorWindowContentsTemplate:Clone()
	contents.Err.Text = err
	window:AddChildren(contents)
	return window
end

do -- taskbar updating
	function Laptop.UpdateTaskbar(self: Module)
		for icon, a in self._taskbarApplications do
			local app = a :: Application.Class
			if Application.Applications[app:GetName()] ~= app or (not app.OnTaskBar and not Window.AppHasWindow(app)) then
				app:SetTaskbarIcon(nil)
				self._taskbarApplications[icon] = nil
				if self._taskbarConns[icon] then
					self._taskbarConns[icon]:Disconnect()
					self._taskbarConns[icon] = nil
				end
				icon:Destroy()
			else
				self:UpdateTaskbarIcon(icon)
			end
		end
		
		for _, app in Application.Applications do
			if (app :: Application.Class):GetTaskbarIcon() then
				continue
			end
			
			if not app.OnTaskBar and not Window.AppHasWindow(app :: Application.Class) then
				continue
			end
			
			self:MakeTaskbarIcon(app :: Application.Class)
		end
		
		self:PlaceTaskbarIcons()
	end

	function Laptop.UpdateTaskbarIcon(self: Module, icon: Application.TaskbarIcon)
		local app = self._taskbarApplications[icon]
		
		if not app then
			return
		end
		
		icon.Icon.Image = app:GetIcon()
		icon.Name = app:GetName()
	end

	function Laptop.MakeTaskbarIcon(self: Module, app: Application.Class): Application.TaskbarIcon
		local icon = TaskbarIconTemplate:Clone()
		
		self._taskbarApplications[icon] = app
		app:SetTaskbarIcon(icon)
		
		self:UpdateTaskbarIcon(icon)
		
		self._taskbarConns[icon] = SurfaceGuiController:ConnectClick(icon, function()
			app:OnTaskbarPress()
		end, true)
		
		return icon
	end

	function Laptop.PlaceTaskbarIcons(self: Module)
		local apps = {} :: {Application.Class}
		
		for icon, app in self._taskbarApplications do
			table.insert(apps, app :: Application.Class)
		end
		
		table.sort(apps, function(appA: Application.Class, appB: Application.Class)		
			if appA.PriorityTaskbar and not appB.PriorityTaskbar then
				return true
			elseif appB.PriorityTaskbar and not appA.PriorityTaskbar then
				return false
			else
				return appB:GetName() > appA:GetName()
			end
		end)
		
		for ind, app in pairs(apps) do
			local icon = app:GetTaskbarIcon()
			if not icon then
				continue
			end
			icon.LayoutOrder = ind
			icon.Parent = gui.Main.Taskbar.Frame
		end
	end
end

do -- desktop updating
	function Laptop.UpdateDesktop(self: Module)
		for obj, frame in self._objIcons do
			if not self.DesktopFolder or (obj :: FSObject.Class):GetFolder() ~= self.DesktopFolder then
				self._objIcons[obj :: FSObject.Class] = nil
				self._iconObjs[frame] = nil
				frame:Destroy()
				
				if self._iconConns[frame] then
					self._iconConns[frame]:Disconnect()
					self._iconConns[frame] = nil
				end
			else
				self:UpdateDesktopIcon(frame)
			end
		end
		
		if self.DesktopFolder then
			local children = {} :: {FSObject.Class}
			pcall(function()
				children = self.DesktopFolder:GetChildren()
			end)
			for _, obj in children do
				if not self._objIcons[obj :: FSObject.Class] then
					self:MakeDesktopIconForObject(obj :: FSObject.Class)
				end
			end
		end
		
		self:PlaceDesktopIcons()
	end

	function Laptop.PlaceDesktopIcons(self: Module)
		local icons = {} :: {DesktopIcon}
		for _, icon in self._objIcons do
			table.insert(icons, icon)
		end
		
		table.sort(icons, function(a, b)
			return a.Name < b.Name
		end)
		
		local rowInd = 1
		for _, icon in icons do
			rowInd = self:_attemptAddIconToRow(icon, rowInd)
		end
		
		for ind = #self._desktopRows, rowInd + 1, -1  do
			local row = self._desktopRows[ind]
			row:Destroy()
			self._desktopRows[ind] = nil
		end
	end

	function Laptop._attemptAddIconToRow(self: Module, icon: DesktopIcon, rowInd: number): number
		local row = self._desktopRows[rowInd]
		if not row then
			row = DesktopRowTemplate:Clone()
			row.LayoutOrder = rowInd
			row.Parent = desktopIconF
			self._desktopRows[rowInd] = row
			
			icon.Parent = row
			return rowInd
		end
		
		icon.Parent = row
		if row.AbsoluteSize.Y > desktopIconF.AbsoluteSize.Y then
			return self:_attemptAddIconToRow(icon, rowInd + 1)
		end
		
		return rowInd
	end

	function Laptop.UpdateDesktopIcon(self: Module, icon: DesktopIcon)
		local obj = self._iconObjs[icon]
		
		if not obj then
			return
		end
		
		icon.TextLabel.Text = obj:GetName()
		icon.Icon.Image = obj:GetIcon()
		icon.Name = obj:GetName()
	end

	function Laptop.MakeDesktopIconForObject(self: Module, obj: FSObject.Class): DesktopIcon
		local icon = DesktopIconTemplate:Clone()
		
		self._iconObjs[icon] = obj
		self._objIcons[obj] = icon
		
		self:UpdateDesktopIcon(icon)
		
		self._iconConns[icon] = SurfaceGuiController:ConnectClick(icon.Icon, function()
			local r, w, e = obj:GetMyPermissions()
			
			if not r then
				return
			end
			
			if obj:GetType() == Enums.ComputerFSObjType.File then
				local file = obj :: ComputerFile.Class
				if string.lower(file:GetExtension() or "") == "sc" then
					if not e then
						return
					end
					
					local rawContent = file:Read()
					local content = nil
					pcall(function()
						content = HTTPService:JSONDecode(rawContent)
					end)
					if content and typeof(content) == "table" and typeof(content.Cmd) == "string" then
						local env = CommandEnvironment.new("")
						local success, result = self:ExecuteCommand(content.Cmd, env)
						env:Destroy()
						if not success then
							self:ErrorPopup(result)
						end
					end
				else
					self:OpenFile(file)
				end
			end
		end, true)
		
		return icon
	end
end

do -- file structure changes
	function Laptop._rootChanged(self: Module)
		local f = nil
		pcall(function()
			local obj = FSObject.ROOT_FOLDER:GetChild("home") :: FSObject.FSFolder
			if obj:GetType() == Enums.ComputerFSObjType.Folder then
				f = obj
			end
		end)
		self:_setHomeFolder(f)
	end

	function Laptop._setHomeFolder(self: Module, folder: FSObject.FSFolder?)
		if self.HomeFolder == folder then
			return
		end
		
		if self._homeConn then
			self._homeConn:Disconnect()
			self._homeConn = nil
		end
		
		self.HomeFolder = folder
		
		if folder then
			self._homeConn = folder.childrenChanged:Connect(function()
				self:_homeFolderChanged()
			end)
			self:_homeFolderChanged()
		end
	end

	function Laptop._homeFolderChanged(self: Module)
		local f = nil
		pcall(function()
			if not self.HomeFolder then
				return
			end
			
			local obj = self.HomeFolder:GetChild("usr") :: FSObject.FSFolder
			if obj:GetType() == Enums.ComputerFSObjType.Folder then
				f = obj
			end
		end)
		self:_setUsrFolder(f)
	end

	function Laptop._setUsrFolder(self: Module, folder: FSObject.FSFolder?)
		if self.UserFolder == folder then
			return
		end

		if self._userConn then
			self._userConn:Disconnect()
			self._userConn = nil
		end

		self.UserFolder = folder

		if folder then
			self._userConn = folder.childrenChanged:Connect(function()
				self:_usrFolderChanged()
			end)
			self:_usrFolderChanged()
		end
	end

	function Laptop._usrFolderChanged(self: Module)
		local f = nil
		pcall(function()
			if not self.UserFolder then
				return
			end
			
			local obj = self.UserFolder:GetChild("Desktop") :: FSObject.FSFolder
			if obj:GetType() == Enums.ComputerFSObjType.Folder then
				f = obj
			end
		end)
		self:_setDesktopFolder(f)
	end

	function Laptop._setDesktopFolder(self: Module, folder: FSObject.FSFolder?)
		if self.DesktopFolder == folder then
			return
		end

		if self._desktopConn then
			self._desktopConn:Disconnect()
			self._desktopConn = nil
		end

		self.DesktopFolder = folder

		if folder then
			self._desktopConn = folder.childrenChanged:Connect(function()
				self:UpdateDesktop()
			end)
			self:UpdateDesktop()
		end
	end
end

export type Module = typeof(Laptop) & {
	_settings: Settings.Class
}
type DesktopIcon = typeof(DesktopIconTemplate)
type DesktopRow = typeof(DesktopRowTemplate)

return Laptop :: Module
