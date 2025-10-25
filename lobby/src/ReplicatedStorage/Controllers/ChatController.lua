--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Enums = require(ReplicatedStorage.Enums)
local Places = require(ReplicatedStorage.Data.Places)

-- CONSTANTS
local player = Players.LocalPlayer
local playerGui = player.PlayerGui
local Gui = playerGui:WaitForChild("ChatUI")
local RobloxChat = playerGui:WaitForChild("Chat")

-- CLASSES
local SyncedValue = require(ReplicatedStorage.Classes.Util.Net.SyncedValue)
local Room = require(ReplicatedStorage.Classes.Map.Room)
local KeyBind =require(ReplicatedStorage.Classes.Core.KeyBind)

-- CONTROLLERS
local KeyBindController = require(ReplicatedStorage.Controllers.KeyBindController)

-- INITIALIZATION


-- CONTROLLER DEF
local ChatController = {
	Name = "TemplateController",
	_transpConn = nil :: RBXScriptConnection?,
	RadioActive = SyncedValue.new(`{player.UserId}_radio`, false),
	Config = {
		InRange = 35,
		OutRange = 70,
		MaxTextSize = 13,
		MinTextSize = 8,
		FadeOutDelay = 8,
		FadeOutTime = 3,
		ErrorColor = Color3.new(0.9,0.2,0.2)
	}
}

-- TYPE DEF
export type Controller = typeof(ChatController)

function ChatController.KnitStart(self: Controller)
	Gui.Radio.Visible = self.RadioActive:Get()
	self.RadioActive.changed:Connect(function()
		Gui.Radio.Visible = self.RadioActive:Get()
	end)
	
	local bind = KeyBindController:GetKeybind(Enums.KeyBind.ToggleChatType)
	bind.pressed:Connect(function()
		self.RadioActive:Set(not self.RadioActive:Get())
	end)
	
	self:UpdateBind(bind)
	bind.keysChanged:Connect(function()
		self:UpdateBind(bind)
	end)
	
	local ChatService = Knit.GetService("ChatService")
	ChatService.NewMessage:Connect(function(message: string, sender: Player, radio: boolean)
		self:ShowPlayerMessage(message, sender, radio)
	end)
	
	ChatService.NewError:Connect(function(message: string)
		self:ShowError(message)
	end)
end

function ChatController.ShowError(self: Controller, message: string)
	local msg = script.Message:Clone()
	msg.Parent = Gui.Messages
	msg.Name = "ERROR"
	msg.Content.Text = message
	msg.Frame.SenderName.Text = `[ERROR]`
	msg.Frame.Radio.Visible = false
	msg.Content.TextColor3 = self.Config.ErrorColor
	msg.Frame.SenderName.TextColor3 = self.Config.ErrorColor

	task.delay(self.Config.FadeOutDelay, function()
		TweenService:Create(msg, TweenInfo.new(self.Config.FadeOutTime, Enum.EasingStyle.Linear), {GroupTransparency = 1}):Play()
		game.Debris:AddItem(msg, self.Config.FadeOutTime)
	end)
end

function ChatController.ShowPlayerMessage(self: Controller, message: string, sender: Player, radio: boolean)
	local distance = 0

	if not radio then
		local myChar = player.Character
		local myHead = myChar and myChar:FindFirstChild("Head")
		local theirChar = player.Character
		local theirHead = theirChar and theirChar:FindFirstChild("Head")

		if not myHead or not theirHead then
			return
		end

		distance = (theirHead.Position - myHead.Position).Magnitude

		if Places.Appartment == game.PlaceId then
			local myRoom = Room.GetRoomPlayerIsIn(player)
			local otherRoom = Room.GetRoomPlayerIsIn(sender)
			if myRoom ~= otherRoom then
				distance = math.huge
			end
		end
	end

	local textSize = self.Config.MinTextSize
	if distance <= self.Config.InRange then
		textSize = self.Config.MaxTextSize
	elseif distance <= self.Config.OutRange then
		local alpha = (1 - (distance - self.Config.InRange)/(self.Config.OutRange - self.Config.InRange))
		textSize = (self.Config.MaxTextSize - self.Config.MinTextSize) * alpha + self.Config.MinTextSize
	else
		return
	end

	local msg = script.Message:Clone()
	msg.Parent = Gui.Messages
	msg.Name = sender.Name
	msg.Content.Text = message
	msg.Frame.SenderName.Text = `[{sender.Name}]`
	msg.Frame.Radio.Visible = radio

	task.delay(self.Config.FadeOutDelay, function()
		TweenService:Create(msg, TweenInfo.new(self.Config.FadeOutTime, Enum.EasingStyle.Linear), {GroupTransparency = 1}):Play()
		game.Debris:AddItem(msg, self.Config.FadeOutTime)
	end)
end

function ChatController.UpdateBind(self: Controller, bind: KeyBind.Class)
	if Gui.Frame:FindFirstChild("BIND") then
		Gui.Frame.BIND:Destroy()
	end
	
	local render = bind:Render() :: TextLabel
	render.Parent = Gui.Frame
	render.Name = "BIND"
end

function ChatController.BeforeLoaded(self: Controller)
	task.spawn(function()
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
		
		self:_setupRobloxChat()
	end)
end

function ChatController._transparencyChanged(self: Controller, transp: number)
	if Gui:FindFirstChild("Frame") then
		Gui.Frame.GroupTransparency = transp
	end
end

function ChatController._handleRobloxChatFrame(self: Controller)
	local ParentFrame = RobloxChat:WaitForChild("Frame"):WaitForChild("ChatBarParentFrame"):WaitForChild("Frame")
	
	if self._transpConn then
		self._transpConn:Disconnect()
		self._transpConn = nil
	end
	
	self:_transparencyChanged(ParentFrame.BackgroundTransparency)
	self._transpConn = ParentFrame:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		self:_transparencyChanged(ParentFrame.BackgroundTransparency)
	end)
	
	local BoxFrame = ParentFrame:WaitForChild("BoxFrame")
	BoxFrame.BackgroundColor3 = Color3.new(0, 0, 0)

	local Frame = BoxFrame:WaitForChild("Frame")
	Frame.TextLabel:Destroy()
	Frame.ChatBar.TextYAlignment = Enum.TextYAlignment.Center
	Frame.ChatBar.Font = Enum.Font.SpecialElite
	Frame.ChatBar.TextSize = 12
	Frame.ChatBar.TextColor3 = Color3.new(1,1,1)
end

function ChatController._setupRobloxChat(self: Controller)
	local player = game.Players.LocalPlayer

	RobloxChat:WaitForChild("Frame"):WaitForChild("ImageButton"):Destroy()
	RobloxChat.Frame:WaitForChild("ChatChannelParentFrame"):Destroy()
	RobloxChat.Frame.AnchorPoint = Vector2.new(0.5, 1)
	RobloxChat.Frame.Position = UDim2.new(0.5, 0, 1, 0)
	RobloxChat.Frame.Size = UDim2.new(0.5,0,0,40)

	local ChatBarParentFrame = RobloxChat.Frame:WaitForChild("ChatBarParentFrame")
	ChatBarParentFrame.AnchorPoint = Vector2.new(0, 1)
	ChatBarParentFrame.Position = UDim2.new(0, 0, 1, 0)
	ChatBarParentFrame.Size = UDim2.new(1, 0, 0, 40)

	self:_handleRobloxChatFrame()
	ChatBarParentFrame.ChildAdded:Connect(function(ch)
		if ch.Name == "Frame" then
			self:_handleRobloxChatFrame()
		end
	end)
	
	ChatBarParentFrame:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		self:_transparencyChanged(ChatBarParentFrame.BackgroundTransparency)
	end)

	local UserInputService = game:GetService("UserInputService")
	UserInputService.InputBegan:Connect(function(input, proc)
		if proc then
			return
		end
		
		if input.KeyCode == Enum.KeyCode.Slash then
			task.wait()
			ChatBarParentFrame.Frame.BoxFrame.Frame.ChatBar:CaptureFocus()
		end
	end)
end

return ChatController