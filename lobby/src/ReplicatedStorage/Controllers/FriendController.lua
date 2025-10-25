--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil = require(ReplicatedStorage.Enums.Util)
local Places = require(ReplicatedStorage.Data.Places)

-- CLASSES
local Friend = require(ReplicatedStorage.Classes.Data.Friend)

-- CONSTANTS
local player = Players.LocalPlayer

-- INITIALIZATION


-- CONTROLLER DEF
local FriendController = {
	Name = "FriendController",
	Config = {
		UpdateInterval = 35 -- function used in update has a fixed 30 second cache
	}
}

-- TYPE DEF
export type Controller = typeof(FriendController)

function FriendController.Initialize(self: Controller)
	local pages
	
	local success, errorM = pcall(function()
		pages = Players:GetFriendsAsync(player.UserId)
	end)
	
	if not success then
		warn("Error initializing friends list in FriendController:\n"..errorM)
		return
	end
	
	while true do
		local page = pages:GetCurrentPage()
		
		for _, friendDat in page do
			local friend = Friend.CreateOrUpdate(
				friendDat.Id,
				friendDat.Username,
				friendDat.DisplayName,
				friendDat.IsOnline and Enums.PlayerState.OnRoblox or Enums.PlayerState.Offline
			)
		end
		
		if pages.IsFinished then
			break
		end
		
		local success, errorM = pcall(function()
			pages:AdvanceToNextPageAsync()
		end)
		
		if not success then
			warn("Error initializing friends list page in FriendController:\n"..errorM)
			break
		end
	end
end

function FriendController.LoadData(self: Controller)
	local friendDats 
	local success, errorM = pcall(function()
		friendDats = player:GetFriendsOnline()
	end)
	
	if not success then
		warn("Error loading online friends:\n"..errorM)
		friendDats = {}
	end

	local updatedIds: {[number]: Friend.Class} = {}

	for _, friendDat in friendDats do
		local id: number = friendDat.VisitorId
		local username: string = friendDat.UserName
		local displayName: string = friendDat.DisplayName
		local location: number = friendDat.LocationType
		local place: number = friendDat.PlaceId
		
		local state = 
			if not friendDat.IsOnline or location == 3 or location == 6 then
				Enums.PlayerState.Offline
			elseif not place then
				Enums.PlayerState.OnRoblox
			elseif place == Places.Appartment then
				Enums.PlayerState.Appartment
			elseif place == Places.Round then
				Enums.PlayerState.InRound
			else
				Enums.PlayerState.Other
		
		local friend: Friend.Class = Friend.CreateOrUpdate(id, username, displayName, state)
		
		updatedIds[id] = friend
	end
	
	for id, friend in Friend.Friends do
		if not updatedIds[id] then
			friend:SetState(Enums.PlayerState.Offline)
		end
	end
end

function FriendController.UpdateLoop(self: Controller)
	while task.wait(self.Config.UpdateInterval) do
		self:LoadData()
	end
end

function FriendController.KnitStart(self: Controller)
	self:Initialize()
	
	task.spawn(function()
		self:LoadData()
		self:UpdateLoop()
	end)
	
	Friend.update:Connect(function(friend: Friend.Class)
		--print(`{friend.displayName} (@{friend.name})'s status just changed to {EnumUtil.GetItemName(Enums.PlayerState, friend:GetState())}`)
	end)
end

return FriendController