--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- CLASSES
local ParentClass = require(ReplicatedStorage.LaptopCode.Classes.Window)
local Application = require(ReplicatedStorage.LaptopCode.Classes.ApplicationBase)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local CommandEnvironment = require(ReplicatedStorage.LaptopCode.Classes.CommandEnvironment)

-- MODULES
local FS = require(ReplicatedStorage.LaptopCode.MainCode.FileSystem)
local Laptop = require(ReplicatedStorage.LaptopCode.MainCode.Main)
local Command = require(ReplicatedStorage.LaptopCode.MainCode.BaseCommand)

local TerminalWindow = {}
TerminalWindow.__index = TerminalWindow
TerminalWindow.Settings = {
	TextUnderlineTransparency = 1,
}

setmetatable(TerminalWindow, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_scrollFrame: ScrollFrame,
	_conns: {RBXScriptConnection|EventEmitter.Connection},
	_env: CommandEnvironment.Class,
	_inpBox: InpBox,
	_content: TextLabel,
	_cursorBox: TextLabel,
	_activeCommand: Command.Command,
	_pastContent: string,
	_blankPast: string,
	_primaryThread: thread,
	_internalKill: EventEmitter.Class<>,
	_controlDown: boolean,
	_executingCommand: boolean,
}, TerminalWindow)) & ParentClass.Class
type ScrollFrame = typeof(script.Parent.UI.Scroll)
type InpBox = typeof(script.Parent.UI.TextBox)

function TerminalWindow.new(application: Application.Class?, size: Vector2?, position: Vector2?, title: string?, minimized: boolean?): Class
	local self = setmetatable({}, TerminalWindow) :: Class
	self:_init(application, size, position, title, minimized)
	
	return self
end

local function toSpaces(str: string): string
	local out = ""
	for i = 1, str:len() do
		local char = str:sub(i, i)
		if char == "\n" then
			out ..= "\n"
		elseif char == "\t" then
			out ..= "\t"
		elseif char == " " then
			out ..= " "
		else
			out ..= "_"
		end
	end
	return out
end

function TerminalWindow._update(self: Class)
	self._content.Text = self._pastContent..self._inpBox.Text
	local blank = toSpaces(self._inpBox.Text)
	local altVisible = tick() % 1 < 0.5
	local transp = TerminalWindow.Settings.TextUnderlineTransparency
	if self._inpBox.CursorPosition ~= -1 and self._inpBox:IsFocused() then
		local s = self._inpBox.SelectionStart
		local c = self._inpBox.CursorPosition
		local char = (altVisible) and "█" or (s ~= -1 and ' ' or '_')
		if s ~= -1 and s ~= c then
			if s > c then
				--blank = blank:sub(1, c-1)
				--	.. char
				--	.. blank:sub(c + 1)
				local before = blank:sub(1, c - 1)
				local middle = blank:sub(c + 1, s-1)
				local after = blank:sub(s)
				blank = before .. `</font><u>` .. char .. middle .. `</u><font transparency="{transp}">`.. after
			else
				--blank = blank:sub(1,c-1)
				--	.. char
				--	.. blank:sub(c + 1)
				local before = blank:sub(1, s-1)
				local middle = blank:sub(s, c - 1)
				local after = blank:sub(c + 1)
				blank = before .. "</font><u>" .. middle .. `</u>` .. char .. `<font transparency="{transp}">` .. after
			end
		else
			blank = blank:sub(1, self._inpBox.CursorPosition-1)
				.. '</font>' .. char .. `<font transparency="{transp}">`
				.. blank:sub(self._inpBox.CursorPosition + 1)
		end
	end
	self._cursorBox.Text = `<font transparency="{transp}">`..self._blankPast..blank.."</font>"
	self._content.Size = UDim2.new(1, 0, 0, self._cursorBox.AbsoluteSize.Y)
end

function TerminalWindow.AddToPastContent(self: Class, text: string)
	self._pastContent ..= text
	self._blankPast ..= toSpaces(text)
end

local function trimSpaces(str: string): string
	while str:sub(1, 1) == " " do
		str = str:sub(2)
	end
	while str:sub(-1, -1) == " " do
		str = str:sub(1, -2)
	end
	return str
end

function TerminalWindow._init(self: Class, application: Application.Class?, size: Vector2?, position: Vector2?, title: string?, minimized: boolean?)
	self._env = CommandEnvironment.new(`/{FS:PathJoin("home", "usr")}/`)
	
	ParentClass._init(self, application, size, position, title, minimized)
	
	for _, child in script.Parent.UI:GetChildren() do
		self:AddChildren(child:Clone())
	end
	
	self._executingCommand = false
	self._controlDown = false
	self._internalKill = EventEmitter.new()
	self._pastContent = ""
	self._blankPast = ""
	self._scrollFrame = self:GetChild("Scroll") :: ScrollFrame
	self._content = self._scrollFrame.Content
	self._cursorBox = self._scrollFrame.Cursor
	self._inpBox = self:GetChild("TextBox") :: InpBox
	
	self._conns = {
		self._scrollFrame:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(function()
			self._scrollFrame.CanvasPosition = Vector2.new(0, self._scrollFrame.AbsoluteCanvasSize.Y - self._scrollFrame.AbsoluteSize.Y)
		end),
		RunService.RenderStepped:Connect(function(dt)
			if self:IsMinimized() then
				return
			end
			
			self:_update()
		end),
		
		self._inpBox.Focused:Connect(function()
			self._inpBox.ZIndex = 0
		end),
		self._inpBox.FocusLost:Connect(function(enter, input: InputObject)
			self._inpBox.ZIndex = 2
			if input and input.KeyCode == Enum.KeyCode.Return then
				local txt = self._inpBox.Text.."\n"
				self:AddToPastContent(txt)
				self._inpBox:CaptureFocus()
				self._env:ProvideInput(txt)
				RunService.RenderStepped:Wait()
				self._inpBox.Text = ""
			end
		end),
		self._internalKill:Connect(function()
			self:Kill()
		end),
		UserInputService.InputBegan:Connect(function(obj)
			if not self._inpBox:IsFocused() then
				return
			end
			if obj.KeyCode == Enum.KeyCode.LeftControl then
				self._controlDown = true
			elseif obj.KeyCode == Enum.KeyCode.C and self._controlDown and self._inpBox.SelectionStart == -1 then
				if self._executingCommand then
					self._inpBox.Text ..= "^C\n"
					self:AddToPastContent(self._inpBox.Text)
					self._inpBox.Text = ""
					self._env:ClearInput()
					self._env:Interrupt()
				else
					self._inpBox.Text ..= "^C\n"
					self:AddToPastContent(self._inpBox.Text)
					self._inpBox.Text = ""
					self._env:ProvideInput("\n")
				end
			end
		end),
		UserInputService.InputEnded:Connect(function(inp)
			if inp == Enum.KeyCode.LeftControl then
				self._controlDown = false
			end
		end),
		self._env.clearTerminal:Connect(function()
			self:Clear()
			if not self._executingCommand then
				self:AddToPastContent(self:GetHeader())
			end
		end),
		self._env.terminalOutputAdded:Connect(function(text, isErr)
			self:AddToPastContent(text)
		end)
	}
	
	self._primaryThread = coroutine.create(function()
		while true do
			self:AddToPastContent(self:GetHeader())
			
			local cmd: string
			while not cmd do
				local inp = self._env:ReadUserInput()
				if inp then
					cmd = inp
				end
			end
			if cmd:sub(-1, -1) == "\n" then
				cmd = cmd:sub(1, -2)
			end
			
			self._executingCommand = true
			local success, message = Laptop:ExecuteCommand(cmd, self._env)
			self._executingCommand = false
		end
	end)
	coroutine.resume(self._primaryThread)
end

function TerminalWindow.Clear(self: Class)
	self._pastContent = ""
	self._blankPast = ""
end

function TerminalWindow.GetHeader(self: Class): string
	return `usr@EctOS: {self._env.path}$\t`
end

function TerminalWindow.Kill(self: Class)
	if coroutine.status(self._primaryThread) ~= "dead" then
		if coroutine.running() == self._primaryThread then
			self._internalKill:Fire()
			return
		else
			coroutine.close(self._primaryThread)
		end
	end
	
	self._env:Destroy()
	
	self._internalKill:Destroy()
	for _, conn in self._conns do
		(conn :: RBXScriptConnection):Disconnect()
	end
	table.clear(self._conns)
	
	ParentClass.Kill(self)
end

return TerminalWindow