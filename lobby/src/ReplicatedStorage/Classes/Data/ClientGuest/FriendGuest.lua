--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Data.ClientGuest)
local Friend = require(ReplicatedStorage.Classes.Data.Friend)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

local FriendGuest = {}
FriendGuest.__index = FriendGuest

setmetatable(FriendGuest, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	friend: Friend.Class,
	_playerChangeConn: EventEmitter.Connection,
	_statusChangeConn: EventEmitter.Connection
}, FriendGuest)) & ParentClass.Class

function FriendGuest.new(friend: Friend.Class): Class
	local self = setmetatable({}, FriendGuest) :: Class
	self:_init(friend)

	return self
end

function FriendGuest._init(self: Class, friend: Friend.Class)
	self.friend = friend
	
	ParentClass._init(self, friend.userId, friend.name, friend.displayName, self:GetStatusColor())
	
	self._playerChangeConn = friend.playerChanged:Connect(function()
		self:UpdateColor()
	end)
	self._statusChangeConn = friend.stateChanged:Connect(function()
		self:UpdateColor()
	end)
end

function FriendGuest.UpdateColor(self: Class)
	self:SetColor(self:GetStatusColor())
end

function FriendGuest.GetStatusColor(self: Class): Color3
	return if self.friend.player then
			ParentClass.Config.PresentColor
		elseif self.friend:GetState() == Enums.PlayerState.Appartment then
			ParentClass.Config.AvailableColor
		elseif self.friend:GetState() == Enums.PlayerState.InRound or self.friend:GetState() == Enums.PlayerState.Other then
			ParentClass.Config.BusyColor
		else
			ParentClass.Config.GoneColor
end

function FriendGuest.Destroy(self: Class)
	self._playerChangeConn:Disconnect()
	self._statusChangeConn:Disconnect()
	
	ParentClass.Destroy(self)
end

function FriendGuest.IsFriend(self: Class): boolean
	return true
end

return FriendGuest