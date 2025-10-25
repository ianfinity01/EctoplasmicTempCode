--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil = require(ReplicatedStorage.Enums.Util)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local KeyBind = require(ReplicatedStorage.Classes.Core.KeyBind)
local BaseClass = require(ReplicatedStorage.BaseClass)

-- CONSTANTS
local player = Players.LocalPlayer
local PlayerGui = player.PlayerGui
local Gui = PlayerGui:WaitForChild("InteractionText")
local main = Gui:WaitForChild("Main")

-- INITIALIZATION
local Text = {}
Text.__index = Text
setmetatable(Text, BaseClass)

-- CONTROLLER DEF
local InteractionTextController = {
	Name = "InteractionTextController",
	Texts = {} :: {Text},
	TextAdded = EventEmitter.new() :: EventEmitter.Class<Text>,
	Updated = EventEmitter.new() :: EventEmitter.Class<>
}

-- TYPE DEF
export type Controller = typeof(InteractionTextController)
export type Text = typeof(setmetatable({} :: {
	text: string,
	bind: KeyBind.Class,
	priority: Enums.InteractionTextPriority,
	_enabled: boolean,
	_bindChangeConn: EventEmitter.Connection?,
}, Text))

function InteractionTextController.KnitStart(self: Controller)
	self.Updated:Connect(function()
		self:Update()
	end)
	
	self:Update()
end

function InteractionTextController.Update(self: Controller)
	for _, existing in main:GetChildren() do
		if existing:IsA("TextLabel") then
			existing:Destroy()
		end
	end
	
	local i = 1
	local last = nil :: TextLabel?
	for _, text in self.Texts :: {Text} do
		if not (text :: Text):IsEnabled() then
			continue
		end
		
		if last then
			last.Text ..= ","
		end
		
		local render = (text :: Text):Render() :: TextLabel
		render.Parent = main
		render.LayoutOrder = i
		
		local textlabel = script.TextLabel:Clone()
		render.TextSize = textlabel.TextSize
		render.TextColor3 = textlabel.TextColor3
		render.TextStrokeColor3 = textlabel.TextStrokeColor3
		render.TextStrokeTransparency = textlabel.TextStrokeTransparency
		render.TextTransparency = textlabel.TextTransparency
		render.FontFace = textlabel.FontFace
		textlabel.Text = tostring(text)
		textlabel.Parent = main
		textlabel.LayoutOrder = i + 1
		last = textlabel
		
		i += 2
	end
end

function InteractionTextController.AddInteraction(self: Controller, bind: KeyBind.Class, text: string, priority: Enums.InteractionTextPriority?): Text
	local obj = setmetatable({}, Text) :: Text
	obj.text = text
	obj.bind = bind
	obj.priority = priority or Enums.InteractionTextPriority.Other
	obj._enabled = true
	
	obj._bindChangeConn = bind.keysChanged:Connect(function()
		self.Updated:Fire()
	end)
	
	local added = false
	for i, t in pairs(self.Texts) do
		if t.priority > obj.priority then
			added = true
			table.insert(self.Texts, i, obj)
			break
		end
	end
	
	if not added then
		table.insert(self.Texts, obj)
	end
	
	self.TextAdded:Fire(obj)
	self.Updated:Fire()
	
	return obj
end

function Text.Remove(self: Text)
	if self._bindChangeConn then
		self._bindChangeConn:Disconnect()
		self._bindChangeConn = nil
	end
	
	local ind = table.find(InteractionTextController.Texts, self)
	
	if not ind then
		return
	end
	
	table.remove(InteractionTextController.Texts, ind)
	InteractionTextController.Updated:Fire()
end

function Text.IsEnabled(self: Text): boolean
	return self._enabled
end

function Text.SetEnabled(self: Text, enabled: boolean)
	if self._enabled == enabled then
		return
	end
	
	self._enabled = enabled
	InteractionTextController.Updated:Fire()
end

function Text.Render(self: Text): KeyBind.RenderedKey
	return self.bind:Render()
end

function Text.SetText(self: Text, text: string)
	if self.text == text then
		return
	end
	
	self.text = text
	InteractionTextController.Updated:Fire()
end

function Text.__tostring(self: Text)
	return self.text
end

return InteractionTextController