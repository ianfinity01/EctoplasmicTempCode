--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Enums = require(ReplicatedStorage.Enums)

-- CLASSES
local Friend = require(ReplicatedStorage.Classes.Data.Friend)

-- CONSTANTS
local player = Players.LocalPlayer
local gui = player.PlayerGui:WaitForChild("Phone")
local screen = gui:WaitForChild("Invites")
local mainFrame = screen:WaitForChild("Main")
local scrollFrame = mainFrame.Inner.Scroll
local InviteFrameTemplate = script.Invite

-- CONTROLLERS
local PhoneController = require(ReplicatedStorage.Controllers.Phone.PhoneController)
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)
local SurfaceGuiController = require(ReplicatedStorage.Controllers.SurfaceGuiController)
local ComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)

-- COMPONENTS
local SlideIn = require(ReplicatedStorage.ClientComponents.UI.SlideIn)

-- INITIALIZATION


-- CONTROLLER DEF
local InvitesController = {
	Name = "InvitesController",
	InviteFrames = {} :: {[number]: InviteFrame},
	FrameConns = {} :: {[InviteFrame]: {RBXScriptConnection}},
	Invites = {},
	_archiveButtonCallback = nil :: ()->()?,
	_travelButtonCallback = nil :: ()->()?
}
type InviteFrame = typeof(InviteFrameTemplate)

-- TYPE DEF
export type Controller = typeof(InvitesController)

function InvitesController.KnitStart(self: Controller)
	SurfaceGuiController:ConnectClick(mainFrame.Close, function()
		PhoneController:CloseApp()
	end)
	
	local playerSettings = SettingsController:GetSettings()
	local oldInvites = playerSettings:Get(Enums.SettingsKey.LastInvites)
	
	local InvitesService = Knit.GetService("InvitesService")	
	local invites = InvitesService:GetInvites():expect()
	
	for _, invite in invites do
		if oldInvites[tostring(invite)] ~= nil then
			self.Invites[tostring(invite)] = oldInvites[tostring(invite)]
		else
			self.Invites[tostring(invite)] = true
			self:GiveInviteNotification(invite)
		end
		local frame = self:MakeInviteFrame(invite)
	end
	
	playerSettings:Set(Enums.SettingsKey.LastInvites, self.Invites)
	
	InvitesService.InviteRecieved:Connect(function(invite)
		self.Invites[tostring(invite)] = true
		self:GiveInviteNotification(invite)
		playerSettings:Set(Enums.SettingsKey.LastInvites, self.Invites)
		local frame = self:MakeInviteFrame(invite)
	end)
	InvitesService.InviteRevoked:Connect(function(invite)
		local frame = self.InviteFrames[invite]
		
		if not frame then
			return
		end
		
		local conns = self.FrameConns[frame]
		self.FrameConns[frame] = nil
		for _, conn in conns do
			conn:Disconnect()
		end
		
		self.InviteFrames[invite] = nil
		frame:Destroy()
		
		self.Invites[tostring(invite)] = nil
		playerSettings:Set(Enums.SettingsKey.LastInvites, self.Invites)
	end)
	
	Friend.friendAdded:Connect(function(friend: Friend.Class)
		if self.Invites[tostring(friend.userId)] then
			self.InviteFrames[friend.userId].Parent = scrollFrame.Friends.Inner
		end
	end)
	Friend.friendRemoved:Connect(function(friend: Friend.Class)
		if self.Invites[tostring(friend.userId)] then
			self.InviteFrames[friend.userId].Parent = scrollFrame.Other.Inner
		end
	end)
	
	SurfaceGuiController:ConnectClick(gui.Invites.Archive.Buttons.Cancel, function()
		self:SetPopupVisible(gui.Invites.Archive, false)
		self._archiveButtonCallback = nil
	end)
	SurfaceGuiController:ConnectClick(gui.Invites.Archive.Buttons.Confirm, function()
		self:SetPopupVisible(gui.Invites.Archive, false)
		if self._archiveButtonCallback then
			self._archiveButtonCallback()
			self._archiveButtonCallback = nil
		end
	end)
	
	SurfaceGuiController:ConnectClick(gui.Invites.Travel.Buttons.Cancel, function()
		self:SetPopupVisible(gui.Invites.Travel, false)
		self._travelButtonCallback = nil
	end)
	SurfaceGuiController:ConnectClick(gui.Invites.Travel.Buttons.Confirm, function()
		self:SetPopupVisible(gui.Invites.Travel, false)
		if self._travelButtonCallback then
			self._travelButtonCallback()
			self._travelButtonCallback = nil
		end
	end)
	
	SurfaceGuiController:ConnectClick(gui.Invites.Info.Buttons.Ok, function()
		self:SetPopupVisible(gui.Invites.Info, false)
	end)
	
	SurfaceGuiController:ConnectClick(mainFrame.Home, function()
		self:SetPopupVisible(gui.Invites.Loading, true)
		gui.Invites.Loading.Title.Text = "Retrieving Residency Info..."
		local s, e = InvitesService:SendHome():expect()
		self:SetPopupVisible(gui.Invites.Loading, false)
		self:SetPopupVisible(gui.Invites.Info, true)
		gui.Invites.Info.Title.Text = e
	end)
	
	self:SetCollapsed(scrollFrame.Archived, true)
	self:SetCollapsed(scrollFrame.Friends, false)
	self:SetCollapsed(scrollFrame.Other, false)
	
	for _, frame in scrollFrame:GetChildren() do
		if not frame:IsA("Frame") then
			continue
		end
		
		SurfaceGuiController:ConnectClick(frame.TextButton, function()
			self:SetCollapsed(frame, frame.Inner.Visible)
		end)
	end
end

function InvitesController.SetCollapsed(self: Controller, frame: Frame & {Inner: Frame, TextButton: TextButton & {Expand: ImageLabel}}, collapsed: boolean)
	frame.TextButton.Expand.Rotation = collapsed and 0 or 180
	frame.Inner.Visible = not collapsed
end

function InvitesController.GiveInviteNotification(self: Controller, invite: number)
	task.spawn(function()
		local name = Players:GetNameFromUserIdAsync(invite)
		local pic = Players:GetUserThumbnailAsync(invite, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
		PhoneController:GiveNotification(
			"Room Invite",
			name.." has invited you as a guest to their room. You will be brought along on their missions if you are in their room.",
			pic,
			"Invites"
		)
	end)
end

function InvitesController.SetPopupVisible(self: Controller, popup: CanvasGroup, visible: boolean)
	local component = ComponentController:GetInstanceComponentByTag(popup, "SlideIn") :: SlideIn.Class?
	if component then
		component:SetVisible(visible)
	end
end

function InvitesController.ShowArchivePopup(self: Controller, title: string, execute: () -> ())
	self:SetPopupVisible(gui.Invites.Archive, true)
	gui.Invites.Archive.Title.Text = title
	self._archiveButtonCallback = execute
end

function InvitesController.ShowTravelPopup(self: Controller, title: string, execute: () -> ())
	self:SetPopupVisible(gui.Invites.Travel, true)
	gui.Invites.Travel.Title.Text = title
	self._travelButtonCallback = execute
end

function InvitesController.AcceptInvite(self: Controller, invite: number)
	self:SetPopupVisible(gui.Invites.Loading, true)
	gui.Invites.Loading.Title.Text = "Retrieving Invite Information..."
	local InvitesService = Knit.GetService("InvitesService")
	local s, e = InvitesService:AcceptInvite(invite):expect()
	self:SetPopupVisible(gui.Invites.Loading, false)
	self:SetPopupVisible(gui.Invites.Info, true)
	gui.Invites.Info.Title.Text = e
end

function InvitesController.MakeInviteFrame(self: Controller, invite: number): InviteFrame
	local playerSettings = SettingsController:GetSettings()
	
	local frame = InviteFrameTemplate:Clone()
	frame.Name = invite
	if self.Invites[tostring(invite)] then
		frame.Parent = Friend.GetFriendByUserId(invite) and scrollFrame.Friends.Inner or scrollFrame.Other.Inner
	else
		frame.Parent = scrollFrame.Archived.Inner
	end
	
	self.InviteFrames[invite] = frame
	self.FrameConns[frame] = {
		SurfaceGuiController:ConnectClick(frame.Main.Archive, function()
			if frame.Parent == scrollFrame.Archived.Inner then
				frame.Parent = Friend.GetFriendByUserId(invite) and scrollFrame.Friends.Inner or scrollFrame.Other.Inner
				self.Invites[tostring(invite)] = true
				playerSettings:Set(Enums.SettingsKey.LastInvites, self.Invites)
			elseif frame.Parent == scrollFrame.Friends.Inner or frame.Parent == scrollFrame.Other.Inner then
				self:ShowArchivePopup("Are you sure you want to Archive this invite?", function()
					if self.Invites[tostring(invite)] ~= nil then
						frame.Parent = scrollFrame.Archived.Inner
						self.Invites[tostring(invite)] = false
						playerSettings:Set(Enums.SettingsKey.LastInvites, self.Invites)
					end
				end)
			end
		end, true),
		SurfaceGuiController:ConnectClick(frame.Main, function()
			self:ShowTravelPopup(`Are you sure you want to travel to {frame.Main.NameLabel.Text}'s room?`, function()
				if self.Invites[tostring(invite)] ~= nil then
					self:AcceptInvite(invite)
				end
			end)
		end)
	}
	
	task.spawn(function()
		local name = Players:GetNameFromUserIdAsync(invite)
		local pic = Players:GetUserThumbnailAsync(invite, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
		frame.Main.NameLabel.Text = name
		frame.Main.ImageLabel.Image = pic
	end)
	
	return frame
end

return InvitesController