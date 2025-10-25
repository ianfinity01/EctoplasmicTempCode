--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserService = game:GetService("UserService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil = require(ReplicatedStorage.Enums.Util)

-- CONTROLLERS
local RoomController = require(ReplicatedStorage.Controllers.RoomController)
local FriendController  = require(ReplicatedStorage.Controllers.FriendController)
local ComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)
local CameraController = require(ReplicatedStorage.Controllers.CameraController)
local SurfaceGuiController = require(ReplicatedStorage.Controllers.SurfaceGuiController)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local PlayerRoom = require(ReplicatedStorage.Classes.Map.PlayerRoom)
local Friend = require(ReplicatedStorage.Classes.Data.Friend)
local Guest = require(ReplicatedStorage.Classes.Data.ClientGuest)
local FriendGuest = require(ReplicatedStorage.Classes.Data.ClientGuest.FriendGuest)
local NonFriendGuest = require(ReplicatedStorage.Classes.Data.ClientGuest.NonFriendGuest)
local Camera = require(ReplicatedStorage.Classes.Core.Camera)
local GuestCamera = require(ReplicatedStorage.Classes.Cameras.GuestCamera)

-- COMPONENTS
local TransitionGradient = require(ReplicatedStorage.ClientComponents.UI.TransitionGradient)
local SlideIn = require(ReplicatedStorage.ClientComponents.UI.SlideIn)
local GuestScreenComponent = require(ReplicatedStorage.ClientComponents.Interactable.Camera.GuestScreen)

-- CONSTANTS
local player = Players.LocalPlayer
local PlayerGui = player.PlayerGui
local Gui = PlayerGui:WaitForChild("Guests")
local FriendFrame = Gui:WaitForChild("Main"):WaitForChild("Friends")
local GuestsFrame = Gui.Main:WaitForChild("Guests")
local FriendSearchBar = FriendFrame:WaitForChild("SearchBar")
local SearchIconGrad = FriendSearchBar:WaitForChild("search"):WaitForChild("UIGradient")
local FriendTemplate = script.FriendTemplate
local GuestTemplate = script.GuestTemplate

-- INITIALIZATION
local CurrentConfirmCallback = nil :: () -> ()?
local nonFriendUpdateUUID = nil :: number?


-- CONTROLLER DEF
local GuestsController = {
	Name = "GuestsController",
	FriendFrames = {} :: {[Friend.Class]: FriendFrame},
	FriendConns = {} :: {[Friend.Class]: {RBXScriptConnection}},
	GuestFrames = {} :: {[Guest.Class]: GuestFrame},
	GuestConns = {} :: {[Guest.Class] : {RBXScriptConnection}},
	Config = {
		PresentColor = Color3.new(0.270588, 1, 0.270588),
		AvailableColor = Color3.new(0.298039, 0.729412, 1),
		BusyColor = Color3.new(1, 1, 0.223529),
		RobloxColor = Color3.new(1, 1, 1),
		OfflineColor = Color3.new(0,0,0),
		InviteDescription = "Inviting a user will notify them and allow them to come to your appartment whenever you are online until you remove them as a guest.",
		UninviteDescription = "This will kick the user from your appartment if they are currently here and prevent them from coming back until re-invited."
	},
	_nonFriendEntryUserId = nil :: number?
}

-- TYPE DEF
export type Controller = typeof(GuestsController)

type FriendFrame = typeof(FriendTemplate)
type GuestFrame = typeof(GuestTemplate)

function GuestsController.KnitInit(self: Controller)
	Gui.Adornee = nil
	Gui.Enabled = true
	Gui.AlwaysOnTop = false
end

function GuestsController.KnitStart(self: Controller)
	local MainTransition = ComponentController:GetInstanceComponentByTag(Gui.Main.UIGradient, "TransitionGradient") :: TransitionGradient.Class
	MainTransition:Transition(1, 4)
	
	if not RoomController.PlayerRoom then
		RoomController.PlayerRoomLoaded:Once(function(room: PlayerRoom.Class)
			self:_myRoomLoaded(room)
		end)
	else
		self:_myRoomLoaded(RoomController.PlayerRoom)
	end
	
	CameraController.CurrentCameraChanged:Connect(function(camera: Camera.Class)
		local MainTransition = ComponentController:GetInstanceComponentByTag(Gui.Main.UIGradient, "TransitionGradient") :: TransitionGradient.Class?

		if not MainTransition then
			return
		end


		if camera:IsA(GuestCamera) then
			Gui.AlwaysOnTop = true
			MainTransition:Transition(0, 4)
		else
			Gui.AlwaysOnTop = false
			MainTransition:Transition(1, 4)
		end
	end)
end

function GuestsController._myRoomLoaded(self: Controller, room: PlayerRoom.Class)
	local InvitesService = Knit.GetService("InvitesService")
	
	Gui.Adornee = room.model.Screen.Screen
	room.model.Screen.ScreenInteract:AddTag("GuestScreen")
	
	FriendSearchBar:GetPropertyChangedSignal("Text"):Connect(function()
		for friend, frame in self.FriendFrames do
			frame.Visible = self:_isSearchVisible(friend)
		end
	end)

	FriendSearchBar.Focused:Connect(function()
		local SearchIconTransition = ComponentController:GetInstanceComponentByTag(SearchIconGrad, "TransitionGradient") :: TransitionGradient.Class?

		if not SearchIconTransition then
			return
		end

		SearchIconTransition:Transition(1, 4)
	end)
	FriendSearchBar.FocusLost:Connect(function()
		local SearchIconTransition = ComponentController:GetInstanceComponentByTag(SearchIconGrad, "TransitionGradient") :: TransitionGradient.Class?

		if not SearchIconTransition then
			return
		end

		SearchIconTransition:Transition(0, 4)
	end)

	Friend.friendAdded:Connect(function(friend: Friend.Class)
		self:_friendLoaded(friend)
	end)

	Friend.friendRemoved:Connect(function(friend: Friend.Class)
		self:_friendRemoved(friend)
	end)

	SurfaceGuiController:ConnectClick(Gui.Confirm.Confirm, function()
		local component = ComponentController:GetInstanceComponentByTag(Gui.Confirm, "SlideIn") :: SlideIn.Class

		component:SetVisible(false)

		if not CurrentConfirmCallback then
			return
		end

		CurrentConfirmCallback()
	end)
	
	SurfaceGuiController:ConnectClick(FriendFrame.NonFriend, function()
		local component = ComponentController:GetInstanceComponentByTag(Gui.NonFriend, "SlideIn") :: SlideIn.Class
		
		component:SetVisible(true)
		
		
	end)
	
	SurfaceGuiController:ConnectClick(Gui.NonFriend.Back, function()
		local component = ComponentController:GetInstanceComponentByTag(Gui.NonFriend, "SlideIn") :: SlideIn.Class

		component:SetVisible(false)
	end)
	
	SurfaceGuiController:ConnectClick(Gui.NonFriend.Invite, function()
		if not self._nonFriendEntryUserId then
			return
		end
		
		local component = ComponentController:GetInstanceComponentByTag(Gui.NonFriend, "SlideIn") :: SlideIn.Class

		component:SetVisible(false)
		
		self:InviteUser(self._nonFriendEntryUserId)
	end)
	
	task.spawn(function()
		self:_updateNonFriendGuest()
	end)
	
	Gui.NonFriend.SearchBar.FocusLost:Connect(function(_, input)
		self:_updateNonFriendGuest()
	end)
	
	Gui.NonFriend.SearchBar:GetPropertyChangedSignal("Text"):Connect(function()
		local text = Gui.NonFriend.SearchBar.Text
		local newText = ""
		for i = 1, text:len() do
			local char = text:sub(i, i)
			if char ~= " " then
				newText ..= char
			end
		end
		Gui.NonFriend.SearchBar.Text = newText
	end)
	
	for _, friend in pairs(Friend.Friends) do
		self:_friendLoaded(friend)
	end
	
	InvitesService.GuestAdded:Connect(function(id: number)
		self:CreateGuest(id)	
	end)
	
	InvitesService.GuestRemoved:Connect(function(id: number)
		self:RemoveGuest(id)
	end)
	
	task.spawn(function()
		for _, id: number in InvitesService:GetMyGuests():expect() do			
			if Guest.GetGuest(id) then
				continue
			end
			
			self:CreateGuest(id)
		end
	end)
end

function GuestsController._updateNonFriendGuest(self: Controller)
	local text = Gui.NonFriend.SearchBar.Text
	if text == "" then
		Gui.NonFriend.HeadshotBg.Visible = false
		Gui.NonFriend.Headshot.Visible = false
		Gui.NonFriend.Error.Visible = false
		Gui.NonFriend.NameInfo.Visible = false
		Gui.NonFriend.Dots.Visible = false
		Gui.NonFriend.Invite.Active = false
		Gui.NonFriend.Invite.ImageTransparency = 0.5
		self._nonFriendEntryUserId = nil
		nonFriendUpdateUUID = nil
		return
	else
		local uuid = math.random(-100000, 100000)
		Gui.NonFriend.HeadshotBg.Visible = false
		Gui.NonFriend.Headshot.Visible = false
		Gui.NonFriend.Error.Visible = false
		Gui.NonFriend.NameInfo.Visible = false
		Gui.NonFriend.Dots.Visible = true
		Gui.NonFriend.Invite.Active = false
		Gui.NonFriend.Invite.ImageTransparency = 0.5
		self._nonFriendEntryUserId = nil
		nonFriendUpdateUUID = uuid
		local userId = nil
		local s, e = pcall(function()
			userId = Players:GetUserIdFromNameAsync(text)
		end)
		
		if nonFriendUpdateUUID ~= uuid then
			return
		end
		
		if not s or not userId then
			Gui.NonFriend.Error.Visible = true
			Gui.NonFriend.Dots.Visible = false
			if e then
				warn("Error trying to retrieve userid:\n"..e)
			end
			return
		end
		
		local usernames 
		s, e = pcall(function()
			usernames = UserService:GetUserInfosByUserIdsAsync({userId})
		end)
		
		if nonFriendUpdateUUID ~= uuid then
			return
		end

		if not s or not usernames or not usernames[1] then
			Gui.NonFriend.Error.Visible = true
			Gui.NonFriend.Dots.Visible = false
			if e then
				warn("Error trying to retrieve username:\n"..e)
			end
			return
		end
		
		local username = usernames[1].Username
		local displayName = usernames[1].DisplayName
		
		local pfp
		s, e = pcall(function()
			pfp = Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
		
		if nonFriendUpdateUUID ~= uuid then
			return
		end
		
		if not s or not pfp then
			Gui.NonFriend.Error.Visible = true
			Gui.NonFriend.Dots.Visible = false
			if e then
				warn("Error trying to retrieve pfp:\n"..e)
			end
			return
		end
		
		Gui.NonFriend.HeadshotBg.Visible = true
		Gui.NonFriend.Headshot.Visible = true
		Gui.NonFriend.Error.Visible = false
		Gui.NonFriend.NameInfo.Visible = true
		Gui.NonFriend.Dots.Visible = false
		Gui.NonFriend.Invite.Active = true
		Gui.NonFriend.Invite.ImageTransparency = 0
		
		Gui.NonFriend.Headshot.Image = pfp
		if not displayName or username == displayName then
			Gui.NonFriend.NameInfo.Username.Text = ""
			Gui.NonFriend.NameInfo.Display.Text = username
		else
			Gui.NonFriend.NameInfo.Username.Text = `(@{username})`
			Gui.NonFriend.NameInfo.Display.Text = displayName
		end
		
		self._nonFriendEntryUserId = userId
	end
	
end

function GuestsController._updatePresentCount(self: Controller)
	GuestsFrame.Top.Online.Text = `({Guest.GetPresentCount()} Present)`
end

function GuestsController._updateGuestCount(self: Controller)
	GuestsFrame.Top.Count.Text = `({Guest.GetGuestCount()}/{PlayerRoom.MAX_GUESTS})`
	self:_updatePresentCount()
end

function GuestsController._friendRemoved(self: Controller, friend: Friend.Class)
	local frame = self.FriendFrames[friend]

	if frame then
		frame:Destroy()
		self.FriendFrames[friend] = nil
	end

	local conns = self.FriendConns[friend]

	if conns then
		for _, conn in pairs(conns) do
			conn:Disconnect()
		end

		self.FriendConns[friend] = nil
	end

	-- change the type of guest
	local guest = Guest.GetGuest(friend.userId)
	if not guest or not guest:IsFriend() then
		return
	end

	local frame = self.GuestFrames[guest]
	if not frame then
		return
	end

	guest:Destroy()
	guest = NonFriendGuest.new(friend.userId)
	self.GuestFrames[guest] = frame

	self:_updateGuestFrame(frame)
end

function GuestsController._friendLoaded(self: Controller, friend: Friend.Class)
	self:_createFriendFrame(friend)

	-- change the type of guest
	local guest = Guest.GetGuest(friend.userId)
	if not guest or guest:IsFriend() then
		return
	end
	
	local frame = self.GuestFrames[guest]
	if not frame then
		return
	end

	guest:Destroy()
	guest = FriendGuest.new(friend)
	self.GuestFrames[guest] = frame

	self:_updateGuestFrame(frame)
	self:_updateConnections(guest)
end

function GuestsController.CreateGuest(self: Controller, userId: number): Guest.Class
	local friend = Friend.GetFriendByUserId(userId)
	
	local guest: Guest.Class
	
	if friend then
		guest = FriendGuest.new(friend)
	else
		guest = NonFriendGuest.new(userId)
	end
	
	self:_createGuestFrame(guest)
	
	self:_updateGuestCount()
	
	return guest
end

function GuestsController.RemoveGuest(self: Controller, userId: number)
	local guest = Guest.GetGuest(userId)
	if not guest then
		return
	end
	
	guest:Destroy()
	local frame = self.GuestFrames[guest]
	self:_updateGuestCount()
	
	if not frame then
		return
	end
	
	frame:Destroy()
	self.GuestFrames[guest] = nil
end

function GuestsController.InviteUser(self: Controller, userId: number): (boolean, string?)
	if Gui.Dots.Visible then
		return false, "Unexpected error"
	end
	
	Gui.Dots.Visible = true
	local InvitesService = Knit.GetService("InvitesService")
	local success: boolean, message: string? = InvitesService:InviteGuest(userId):expect()
	Gui.Dots.Visible = false

	if not success and message then
		self:DisplayNotification("An Error Occurred", message)
	end

	return success, message
end

function GuestsController.UninviteUser(self: Controller, userId: number): (boolean, string?)
	if Gui.Dots.Visible then
		return false, "Unexpected error"
	end
	
	Gui.Dots.Visible = true
	local InvitesService = Knit.GetService("InvitesService")
	local success: boolean, message: string? = InvitesService:UninviteGuest(userId):expect()
	Gui.Dots.Visible = false

	if not success and message then
		self:DisplayNotification("An Error Occurred", message)
	end

	return success, message
end

function GuestsController.DisplayNotification(self: Controller, title: string, message: string)
	local component = ComponentController:GetInstanceComponentByTag(Gui.Notification, "SlideIn") :: SlideIn.Class
	if not component then
		return
	end
	
	component:SetVisible(true)

	Gui.Notification.Title.Text = title
	Gui.Notification.Description.Text = message
end

function GuestsController.DisplayConfirm(self: Controller, title: string, description: string, confirm: () -> ())
	CurrentConfirmCallback = confirm
	
	local component = ComponentController:GetInstanceComponentByTag(Gui.Confirm, "SlideIn") :: SlideIn.Class
	if not component then
		return
	end
	
	component:SetVisible(true)

	Gui.Confirm.Title.Text = title
	Gui.Confirm.Description.Text = description
end

function GuestsController._isSearchVisible(self: Controller, friend: Friend.Class): boolean
	local query = FriendSearchBar.Text
	return not not (
			string.find(friend.name:lower(), query:lower())
		or string.find(friend.displayName:lower(), query:lower())
	)
end

function GuestsController._createFriendFrame(self: Controller, friend: Friend.Class, dontSort: boolean?): FriendFrame
	local frame = FriendTemplate:Clone()
	
	self.FriendFrames[friend] = frame
	
	local conns = {}
	
	frame.Parent = FriendFrame.List
	frame.Headshot.Image = friend.headshot or ""
	
	frame.InviteButton.TextTransparency = 1
	frame.InviteButton.BackgroundTransparency = 1
	table.insert(conns, SurfaceGuiController:ConnectHover(frame.InviteButton, function()
		if Guest.GetGuest(friend.userId) then
			return
		end
		
		TweenService:Create(
			frame.InviteButton,
			TweenInfo.new(
				0.5,
				Enum.EasingStyle.Linear
			),
			{
				TextTransparency = 0,
				BackgroundTransparency = 0.5
			}
		):Play()
	end))
	table.insert(conns, SurfaceGuiController:ConnectHoverEnd(frame.InviteButton, function()
		TweenService:Create(
			frame.InviteButton,
			TweenInfo.new(
				0.5,
				Enum.EasingStyle.Linear
			),
			{
				TextTransparency = 1,
				BackgroundTransparency = 1
			}
		):Play()
	end))
	table.insert(conns, SurfaceGuiController:ConnectClick(frame.InviteButton, function()
		if Guest.GetGuest(friend.userId) then
			return
		end
		
		frame.InviteButton.TextTransparency = 1
		frame.InviteButton.BackgroundTransparency = 1
		self:DisplayConfirm(`Invite {friend.name}?`, self.Config.InviteDescription, function()
			self:InviteUser(friend.userId)
		end)
	end))
	
	if not friend.headshot then
		table.insert(conns, friend.headshotLoaded:Once(function(headshot)
			frame.Headshot.Image = headshot
		end))
	end
	
	self:_updateFriendFrame(frame, dontSort)
	
	table.insert(conns, friend.stateChanged:Connect(function()
		self:_updateFriendFrame(frame)
	end))
	
	self.FriendConns[friend] = conns
	
	return frame
end

function GuestsController._updateFriendFrame(self: Controller, friendFrame: FriendFrame, dontSort: boolean?)
	local friend: Friend.Class
	for fri, fra in self.FriendFrames do
		if fra == friendFrame then
			friend = fri
		end
	end
	
	if not friend then
		return
	end
	
	friendFrame.Name = friend.name
	friendFrame.NameFrame.Username.Text = `(@{friend.name})`
	friendFrame.NameFrame.Display.Text = friend.displayName
	friendFrame.Status.Text = EnumUtil.GetItemName(Enums.PlayerState, friend:GetState())
	friendFrame.Headshot.OnlineMarker.BackgroundColor3 = if friend.player then
			self.Config.PresentColor
		elseif friend:GetState() == Enums.PlayerState.Appartment then
			self.Config.AvailableColor
		elseif friend:GetState() == Enums.PlayerState.Other or friend:GetState() == Enums.PlayerState.InRound then
			self.Config.BusyColor
		elseif friend:GetState() == Enums.PlayerState.OnRoblox then
			self.Config.RobloxColor
		else
			self.Config.OfflineColor
		
	friendFrame.Visible = self:_isSearchVisible(friend)
	
	if not dontSort then
		self:_sortFriends()
	end
end

function GuestsController._updateConnections(self: Controller, guest: Guest.Class)
	local frame = self.GuestFrames[guest]
	if not frame then
		return
	end
	
	if self.GuestConns[guest] then
		for _, conn in self.GuestConns[guest] do
			conn:Disconnect()
		end
	end
	
	local conns = {} :: {RBXScriptConnection|EventEmitter.Connection}
	
	table.insert(conns, guest.changed:Connect(function()
		self:_updatePresentCount()
		self:_updateGuestFrame(frame)
	end))

	table.insert(conns, SurfaceGuiController:ConnectClick(frame.RemoveBttn, function()
		self:DisplayConfirm(`Uninvite {guest.username}?`, self.Config.UninviteDescription, function()
			self:UninviteUser(guest.userId)
		end)
	end))

	self.GuestConns[guest] = conns
end

function GuestsController._createGuestFrame(self: Controller, guest: Guest.Class): GuestFrame
	local frame = GuestTemplate:Clone()

	self.GuestFrames[guest] = frame

	frame.Parent = GuestsFrame.List

	self:_updateGuestFrame(frame)

	self:_updateConnections(guest)

	return frame
end

function GuestsController._updateGuestFrame(self: Controller, guestFrame: GuestFrame)
	local guest
	for gue, fra in self.GuestFrames do
		if fra == guestFrame then
			guest = gue
		end
	end
	
	if not guest then
		return
	end
	
	guestFrame.Headshot.Image = guest.headshot
	guestFrame.Name = guest.username
	guestFrame.NameFrame.Username.Text = `(@{guest.username})`
	guestFrame.NameFrame.Display.Text = guest.displayName
	guestFrame.Headshot.OnlineMarker.Visible = guest.stateColor ~= Guest.Config.InvisibleColor
	guestFrame.Headshot.OnlineMarker.BackgroundColor3 = guest.stateColor
end

function GuestsController._sortFriends(self: Controller)
	local friends = {}
	for friend, frame in self.FriendFrames do
		table.insert(friends, friend :: Friend.Class)
	end
	
	table.sort(friends, function(a: Friend.Class, b: Friend.Class)
		
		if a:GetState() == b:GetState() then
			return a.name < b.name
		else
			return a:GetState() > b:GetState()
		end
	end)
	
	for i, friend in friends do
		local frame = self.FriendFrames[friend :: Friend.Class]
		frame.LayoutOrder = i
	end
end

return GuestsController