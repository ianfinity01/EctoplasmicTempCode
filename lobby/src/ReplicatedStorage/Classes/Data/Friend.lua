--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ParentClass = require(ReplicatedStorage.BaseClass)

local Friend = {}
Friend.__index = Friend
Friend.Friends = {}
Friend.update = EventEmitter.new()
Friend.friendAdded = EventEmitter.new()
Friend.friendRemoved = EventEmitter.new()
setmetatable(Friend, ParentClass)

-- TYPEDEF
export type Class = typeof(setmetatable({}::{
	userId: number,
	name: string,
	displayName: string,
	_state: Enums.PlayerState,
	stateChanged: EventEmitter.Class<Enums.PlayerState>,
	player: Player?,
	playerChanged: EventEmitter.Class<Player>,
	headshot: string?,
	headshotLoaded: EventEmitter.Class<string>
}, Friend)) & ParentClass.Class

function Friend.new(userId: number, name: string, displayName: string, state: Enums.PlayerState): Class
	local self = setmetatable({}, Friend) :: Class
	self:_init(userId, name, displayName, state)
	
	return self
end

function Friend._init(self: Class, userId: number, name: string, displayName: string, state: Enums.PlayerState)
	ParentClass._init(self)
	
	if Friend.Friends[userId] then
		error('A Friend object has already been created for this userId.')
	end
	
	self._state = state
	self.userId = userId
	self.name = name
	self.displayName = displayName
	self.stateChanged = EventEmitter.new()
	self.player = Players:GetPlayerByUserId(userId)
	self.playerChanged = EventEmitter.new()
	self.headshotLoaded = EventEmitter.new()
	
	task.spawn(function()
		local s, e = pcall(function()
			self.headshot = Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size420x420)
		end)
		if not s then
			warn(e)
			self.headshot = ""
		end
		if not self.headshotLoaded:IsDestroyed() then
			self.headshotLoaded:Fire(self.headshot)
		end
	end)
	
	Friend.Friends[userId] = self
	Friend.friendAdded:Fire(self)
end

function Friend.CreateOrUpdate(userId: number, name: string, displayName: string, state: Enums.PlayerState): Class
	local friend = Friend.GetFriendByUserId(userId)
	
	if friend then
		friend:SetState(state)
		friend.name = name
		friend.displayName = displayName
	else
		friend = Friend.new(userId, name, displayName, state)
	end
	
	return friend :: Class
end

function Friend.Update(userId, state: Enums.PlayerState)
	local friend = Friend.GetFriendByUserId(userId)
	
	if not friend then
		return
	end
	
	friend:SetState(state)
end

function Friend.Destroy(self: Class)
	if Friend.Friends[self.userId] == self then
		Friend.Friends[self.userId] = nil
	end
	
	self.stateChanged:Destroy()
	self.playerChanged:Destroy()
	self.headshotLoaded:Destroy()
	
	Friend.friendRemoved:Fire(self)
end

function Friend.SetState(self: Class, state: Enums.PlayerState)
	if self._state == state then
		return
	end
	
	self._state = state
	self.stateChanged:Fire(state)
	Friend.update:Fire(self)
end

function Friend.GetState(self: Class): Enums.PlayerState
	return self._state
end

function Friend.GetFriendByUserId(userId: number): Class?
	return Friend.Friends[userId]
end

Players.PlayerAdded:Connect(function(player)
	local friend = Friend.GetFriendByUserId(player.UserId)
	
	if friend then
		friend.player = player
		friend.playerChanged:Fire(player)
	end
end)
Players.PlayerRemoving:Connect(function(player)
	local friend = Friend.GetFriendByUserId(player.UserId)

	if friend then
		friend.player = nil
		friend.playerChanged:Fire(player)
	end
end)

return Friend