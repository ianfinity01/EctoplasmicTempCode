--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local Players = game:GetService("Players")
local UserService = game:GetService("UserService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Data.ClientGuest)
local Friend = require(ReplicatedStorage.Classes.Data.Friend)
local Promise = require(ReplicatedStorage.Packages.Promise)

local NonFriendGuest = {}
NonFriendGuest.__index = NonFriendGuest

setmetatable(NonFriendGuest, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_playerJoinConn: RBXScriptConnection,
	_playerLeaveConn: RBXScriptConnection
}, NonFriendGuest)) & ParentClass.Class

function NonFriendGuest.new(userId: number): Class
	local self = setmetatable({}, NonFriendGuest) :: Class
	self:_init(userId)

	return self
end

function NonFriendGuest._init(self: Class, userId: number)
	self.userId = userId -- gotta load this pre-emptively so that self:GetStatusColor() works.
	ParentClass._init(self, userId, "-loading-", "-loading-", self:GetStatusColor())
	
	self._playerJoinConn = Players.PlayerAdded:Connect(function(player)
		if player.UserId ~= userId then
			return
		end
		
		self:UpdateColor()
	end)
	self._playerLeaveConn = Players.PlayerRemoving:Connect(function(player)
		if player.UserId ~= userId then
			return
		end
		
		self:UpdateColor()
	end)
	
	
	task.spawn(function()
		local s, e = pcall(function()
			local dat = UserService:GetUserInfosByUserIdsAsync({self.userId})[1]
			
			if not dat then
				error("Did not find name data for userId "..self.userId)
			end
			
			self.username = dat.Username
			self.displayName = dat.DisplayName
		end)
		if not s then
			warn(e)
			self.username = "ERR-DIDNOTLOAD"
			self.displayName = "ERR-DIDNOTLOAD"
		end
		if not self.changed:IsDestroyed() then
			self.changed:Fire()
		end
	end)
	
	local success, result = pcall(function()
		return Players:GetNameFromUserIdAsync(self.userId)
	end)
end

function NonFriendGuest.UpdateColor(self: Class)
	self:SetColor(self:GetStatusColor())
end

function NonFriendGuest.GetStatusColor(self: Class): Color3
	return if Players:GetPlayerByUserId(self.userId) then
			ParentClass.Config.PresentColor
		else
			ParentClass.Config.InvisibleColor
end

function NonFriendGuest.Destroy(self: Class)
	self._playerJoinConn:Disconnect()
	self._playerLeaveConn:Disconnect()
	
	ParentClass.Destroy(self)
end

return NonFriendGuest