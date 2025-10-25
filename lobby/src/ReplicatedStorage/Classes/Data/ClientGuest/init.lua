--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ParentClass = require(ReplicatedStorage.BaseClass)

local ClientGuest = {}
ClientGuest.__index = ClientGuest
ClientGuest.newGuest = EventEmitter.new()
ClientGuest.guests = {}
ClientGuest.Config = {
	PresentColor = Color3.new(0.270588, 1, 0.270588),
	AvailableColor = Color3.new(0.298039, 0.729412, 1),
	BusyColor = Color3.new(1, 1, 0.223529),
	GoneColor = Color3.new(0.490196, 0.490196, 0.490196),
	InvisibleColor = Color3.new(0.176471, 0.176471, 0.203922)
}
setmetatable(ClientGuest, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	userId: number,
	username: string,
	displayName: string,
	stateColor: Color3,
	changed: EventEmitter.Class<>,
	headshot: string
}, ClientGuest)) & ParentClass.Class

function ClientGuest.new(): Class
	error(`Attempt to create object of abstract class {script.Name}.`)
end

function ClientGuest._init(self: Class, userId: number, username: string, displayName: string, stateColor: Color3)
	ParentClass._init(self)
	
	if not userId then
		error("UserId not specified in creation of guest!")
	end
	
	if self.guests[userId] then
		error("Guest already exists with userId "..userId)
	end
	
	self.userId = userId
	self.username = username
	self.displayName = displayName
	self.stateColor = stateColor
	self.changed = EventEmitter.new()
	self.headshot = ""
	
	task.spawn(function()
		local s, e = pcall(function()
			self.headshot = Players:GetUserThumbnailAsync(self.userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size420x420)
		end)
		if not s then
			warn(e)
		elseif not self.changed:IsDestroyed() then
			self.changed:Fire()
		end
	end)
	
	self.guests[self.userId] = self
end

function ClientGuest.SetColor(self: Class, stateColor: Color3)
	self.stateColor = stateColor
	self.changed:Fire()
end

function ClientGuest.Destroy(self: Class)
	self.changed:Destroy()
	
	if self.guests[self.userId] == self then
		self.guests[self.userId] = nil
	end
end

function ClientGuest.GetGuest(userId: number): Class?
	return ClientGuest.guests[userId]
end

function ClientGuest.IsFriend(self: Class): boolean
	return false
end

function ClientGuest.GetPlayer(self: Class): Player?
	return Players:GetPlayerByUserId(self.userId)
end

function ClientGuest.GetGuestCount(): number
	local c = 0
	for _, g in ClientGuest.guests do
		c += 1
	end
	return c
end

function ClientGuest.GetPresentCount(): number
	local c = 0
	for _, g in ClientGuest.guests do
		c += (g::Class):GetPlayer() and 1 or 0
	end
	return c
end

return ClientGuest