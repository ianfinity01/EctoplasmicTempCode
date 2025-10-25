--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local TeleportService = game:GetService("TeleportService")
local DatastoreService = game:GetService("DataStoreService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)
local Places = require(ReplicatedStorage.Data.Places)
local SendPlayerToFloor = require(ServerScriptService.Modules.SendPlayerToFloor)
local FloorNumberFromID = require(ServerScriptService.Modules.FloorNumberFromID)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local PlayerRoom = require(ServerScriptService.Classes.Map.PlayerRoom)

-- CONSTANTS
local StatusMemoryStore = MemoryStoreService:GetHashMap("StatusMemoryStore")
local FloorServerMemoryStore = MemoryStoreService:GetHashMap("FloorServerMemoryStore")
local PlayerAddressDatastore = DatastoreService:GetDataStore("PlayerAddressDatastore")
local APPARTMENTS_TELEPORT_IMAGE = "rbxassetid://18473122830"

-- SERVICES
local QuotaService = require(ServerScriptService.Services.QuotaService)
local ElevatorService = require(ServerScriptService.Services.ElevatorService)
local NotificationService = require(ServerScriptService.Services.NotificationService)
local FloorService = require(ServerScriptService.Services.FloorService)
local RegionService = require(ServerScriptService.Services.RegionService)

-- DATASTORES
--[[
userId -> {
	friendsOnly: boolean,
	invites: {userId} -- the inviters
}
]]
local RoomInviteDataStore = DataStoreService:GetDataStore("RoomInvites")


-- SERVICE DEF
local InvitesService = {
	Name = "InvitesService",
	Client = {
		InviteRecieved = Knit.CreateSignal(),
		InviteRevoked = Knit.CreateSignal(),
		GuestAdded = Knit.CreateSignal(),
		GuestRemoved = Knit.CreateSignal()
	},
	PlayerInvites = {} :: {[Player]: {number}},
	InvitationSubscriptions = {} :: {[Player]: RBXScriptConnection},
	PlayerInviteRecieved = EventEmitter.new() :: EventEmitter.Class<Player, number>, 
	PlayerInviteRevoked = EventEmitter.new() :: EventEmitter.Class<Player, number>
}

-- TYPEDEF
export type Service = typeof(InvitesService)

function InvitesService.KnitStart(self: Service)
	PlayerRoom.RoomGuestAdded:Connect(function(room: PlayerRoom.Class, guestId: number)
		local owner = room.player
		if owner then
			self.Client.GuestAdded:Fire(owner, guestId)
		end
	end)

	PlayerRoom.RoomGuestRemoved:Connect(function(room: PlayerRoom.Class, guestId: number)
		local owner = room.player
		if owner then
			self.Client.GuestRemoved:Fire(owner, guestId)
		end
	end)
	
	self.PlayerInviteRecieved:Connect(function(player: Player, invite: number)
		self.Client.InviteRecieved:Fire(player, invite)
	end)
	
	self.PlayerInviteRevoked:Connect(function(player: Player, invite: number)
		self.Client.InviteRevoked:Fire(player, invite)
	end)
	
	for _, player in Players:GetPlayers() do
		self:_subscribePlayerInvite(player)
		task.spawn(function()
			self:_loadPlayerInvites(player)
		end)
	end
	
	Players.PlayerAdded:Connect(function(player)
		self:_subscribePlayerInvite(player)
		self:_loadPlayerInvites(player)
	end)
	
	Players.PlayerRemoving:Connect(function(player)
		self.PlayerInvites[player] = nil
		
		local conn = self.InvitationSubscriptions[player]
		
		if not conn then
			return
		end
		
		conn:Disconnect()
	end)
end

function InvitesService._subscribePlayerInvite(self: Service, player: Player)
	MessagingService:SubscribeAsync(`{player.UserId}_invite`, function(message)
		local data = message.Data
		if not data then
			return
		end
		
		local msgType = data[1]
		local userId = data[2]
		
		if not msgType or not userId then
			return
		end
		
		if data[1] == Enums.InviteMessageType.Invite then
			local found = table.find(self.PlayerInvites[player], userId)
			
			if found then
				return
			end
			
			table.insert(self.PlayerInvites[player], userId)
			self.PlayerInviteRecieved:Fire(player, userId)
		elseif data[2] == Enums.InviteMessageType.Uninvite then
			local found = table.find(self.PlayerInvites[player], userId)

			if not found then
				return
			end

			table.remove(self.PlayerInvites[player], found)
			self.PlayerInviteRevoked:Fire(player, userId)
		end
	end)
end

function InvitesService._loadPlayerInvites(self: Service, player: Player)
	local quota = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.GetDataManagement)
	local reservation

	local success, errorM = pcall(function()
		reservation = quota:Reserve(1)
	end)
	
	if not success then
		player:Kick("An unexpected error occured while trying to load your invites.")
		warn(`ERR: Failed to reserve quota for retrieving {player.Name}'s invites\n{errorM}`)
		return
	end
	
	local inviteData
	success, errorM = pcall(function()
		inviteData = RoomInviteDataStore:GetAsync(player.UserId)
	end)
	
	self.PlayerInvites[player] = self.PlayerInvites[player] or {}
	
	if not success then
		warn(`ERR: Failed to load {player.Name}'s invites, defaulting.\n{errorM}`)
		return
	end
	
	if not inviteData then
		return
	end
	
	for _, invite in (inviteData.invites or {}) do
		if table.find(self.PlayerInvites[player], invite) then
			continue
		end
		
		table.insert(self.PlayerInvites[player], invite)
	end
end

function InvitesService.GetInvites(self: Service, player: Player): {number}
	repeat task.wait() until InvitesService.PlayerInvites[player]
	return InvitesService.PlayerInvites[player]
end

function InvitesService.Client:GetInvites(player: Player): {number}
	return InvitesService:GetInvites(player)
end

function InvitesService.Client:SetFriendsOnly(player: Player, friendsOnly: boolean): (boolean, string?)
	if typeof(friendsOnly) ~= "boolean" then
		return false, "Invalid argument."
	end
	
	local quota = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.SetDataManagement)
	local quota2 = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.GetDataManagement)
	local reservation, reservation2

	local success, errorM = pcall(function()
		reservation = quota:Reserve(1)
	end)
	
	if not success then
		return false, "You are sending too many requests, please wait a minute."
	end
	
	success, errorM = pcall(function()
		reservation2 = quota2:Reserve(1)
	end)

	if not success then
		quota:ForgiveReservation(reservation)
		return false, "You are sending too many requests, please wait a minute."
	end

	success, errorM = pcall(function()
		RoomInviteDataStore:UpdateAsync(player.UserId, function(invitesData)
			if not invitesData then
				return {
					friendsOnly = friendsOnly,
					invites = {}
				}
			end

			invitesData.friendsOnly = friendsOnly
			return invitesData
		end)
	end)
	
	quota:FulfillReservation(reservation)
	quota2:FulfillReservation(reservation2)
	
	if not success then
		warn("Error while trying to update player's friendsOnly invites setting:\n"..errorM)
		return false, "Failed to update data, roblox servers may be experiencing issues."
	end
	
	return true
end

function InvitesService.Client:InviteGuest(player: Player, userId: number): (boolean, string?)
	if typeof(userId) ~= "number" then
		return false, "Invalid argument."
	end
	
	local room = PlayerRoom.GetPlayerRoom(player)

	if not room then
		return false, "How in the world did you get here-"
	end

	local added = room:AddGuest(userId)
	if not added then
		return false, "You are at the maximum number of guests."
	end

	local quota = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.SetDataManagement)
	local quota2 = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.GetDataManagement)
	local reservation, reservation2

	local success, errorM = pcall(function()
		reservation = quota:Reserve(1)
	end)

	if not success then
		room:RemoveGuest(userId)
		return false, "You are inviting too much, please wait."
	end
	
	success, errorM = pcall(function()
		reservation2 = quota2:Reserve(1)
	end)

	if not success then
		quota:ForgiveReservation(reservation)
		room:RemoveGuest(userId)
		return false, "You are inviting too much, please wait."
	end

	local areFriends = player:IsFriendsWith(userId)

	local failMessage = nil
	success, errorM = pcall(function()
		RoomInviteDataStore:UpdateAsync(userId, function(invites)
			local hasJoined = true
			if not invites then			
				hasJoined = false
				invites = {
					friendsOnly = nil,
					invites = {}
				}
			end

			if invites.friendsOnly and not areFriends then
				failMessage = invites.friendsOnly == nil and
					"This player is not a registered employee (has not joined Ectoplasmic) so you cannot invite them unless you are friends with them." or
					"This player is only accepting room invites from friends."
				return invites
			end

			if not invites.invites then
				invites.invites = {}
			end

			if table.find(invites.invites, player.UserId) then
				return invites
			end

			table.insert(invites.invites, player.UserId)
			return invites
		end)
	end)

	quota:FulfillReservation(reservation)
	quota2:FulfillReservation(reservation2)

	if not success then
		warn(`Datastore error while trying to update {userId}'s invites (add guest):\n{errorM}`)
		room:RemoveGuest(userId)
		return false, "An unexpected error occured, roblox servers may be experiencing issues."
	end

	if failMessage then
		room:RemoveGuest(userId)
		return false, failMessage
	end

	

	success, errorM = pcall(function()
		MessagingService:PublishAsync(`{userId}_invite`, {
			Enums.InviteMessageType.Invite,
			player.UserId
		})
	end)

	if not success then
		warn(`Player invited but failed to send notification. Error messsage:\n{errorM}`)
	end

	return true
end

function InvitesService.Client:UninviteGuest(player: Player, userId: number): (boolean, string?)
	if typeof(userId) ~= "number" then
		return false, "Invalid argument."
	end
	
	local room = PlayerRoom.GetPlayerRoom(player)

	if not room then
		return false, "How in the world did you get here-"
	end

	local quota = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.SetDataManagement)
	local quota2 = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.SetDataManagement)
	local reservation, reservation2

	local success, errorM = pcall(function()
		reservation = quota:Reserve(1)
	end)

	if not success then
		return false, "You are inviting too much, please wait."
	end
	
	success, errorM = pcall(function()
		reservation2 = quota2:Reserve(1)
	end)

	if not success then
		quota:ForgiveReservation(reservation)
		return false, "You are inviting too much, please wait."
	end

	success, errorM = pcall(function()
		RoomInviteDataStore:UpdateAsync(userId, function(invites)
			if not invites then
				return invites
			end

			if not invites.invites then
				return invites
			end

			local ind = table.find(invites.invites, player.UserId)
			if not ind then
				return invites
			end

			table.remove(invites.invites, ind)

			return invites
		end)
	end)

	quota:FulfillReservation(reservation)
	quota2:FulfillReservation(reservation2)

	if not success then
		warn(`Datastore error while trying to update {userId}'s invites (remove guest):\n{errorM}`)
		return false, "An unexpected error occured, roblox servers may be experiencing issues."
	end

	room:RemoveGuest(userId)

	success, errorM = pcall(function()
		MessagingService:PublishAsync(`{userId}_invite`, {
			Enums.InviteMessageType.Uninvite,
			player.UserId
		})
	end)

	if not success then
		warn(`Player uninvited but failed to send notification. Error messsage:\n{errorM}`)
	end

	return true
end

function InvitesService.Client:GetMyGuests(player: Player): {number}
	local room = PlayerRoom.GetPlayerRoom(player)
	if not room then return {} end

	return room.guests
end

function InvitesService.Client:SendHome(player: Player): (boolean, string)
	if FloorService:GetPlayerRoomInd(player) then
		return false, "You are already on your home floor."
	end
	
	local quota = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.GetDataManagement)
	local quota2 = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.MemoryPrepareServer)
	local reservation
	local reservation2 -- THIS RESERVATION ONLY EXISTS TO MAKE SURE THIS QUOTA IS AVAILABLE
	
	local s, e = pcall(function()
		reservation = quota:Reserve(1)
	end)
	
	if not s then
		return false, "You are doing this too fast, please wait a moment."
	end
	
	s, e = pcall(function()
		reservation2 = quota2:Reserve(1)
	end)
	
	if not s then
		quota:ForgiveReservation(reservation)
		return false, "You are doing this too fast, please wait a moment."
	end
	
	local residencyInfo
	s, e = pcall(function()
		residencyInfo = PlayerAddressDatastore:GetAsync(player.UserId)
	end)
	
	quota:FulfillReservation(reservation)
	quota2:ForgiveReservation(reservation2)
	
	if not s or not residencyInfo then
		return false, "Failed to retrieve your residency info."
	end
	
	local region = RegionService:GetPlayerRegionIfLoaded(player)
	if not region then
		return false, "Failed to retrieve your region."
	end
	
	local dat = residencyInfo[region]
	if not dat or not dat.FloorId then
		return false, "Failed to retrieve your residence in your region, please go to the titlescreen."
	end
	
	if dat.FloorId == FloorService.FloorId then
		return false, "Something unexpected went wrong."
	end
	
	local toNum, fromNum = FloorNumberFromID(dat.FloorId), FloorNumberFromID(FloorService.FloorId)
	
	ElevatorService:SetupGroup({player}, function(players)
		for _, plr in players do
			ElevatorService:PlayDoorClose(plr)
			NotificationService:ShowTeleportGui(plr, APPARTMENTS_TELEPORT_IMAGE, "Ectoplasmic GHSI Appartments", "Resident")
		end

		local s, e = pcall(function()
			SendPlayerToFloor(players, quota2, dat.FloorId)
		end)
		if not s then
			warn("Failed to teleport player to invite target:\n"..e)
			for _, plr in players do
				plr:Kick("Teleport failed, please rejoin and try again.")
			end
		end
	end, toNum > fromNum)
	
	return true, "Please enter the elevator to go home."
end

function InvitesService.Client:AcceptInvite(player: Player, invite: number): (boolean, string)
	if not InvitesService.PlayerInvites[player] then
		return false, "Your invites have not loaded correctly."
	end
	if not table.find(InvitesService.PlayerInvites[player], invite) then
		return false, "You do not still have this invite."
	end
	
	local quota = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.MemoryStatus)
	local quota2 = QuotaService:GetPlayerQuota(player, Enums.PlayerQuota.MemoryPrepareServer)
	local reservation
	local reservation2
	
	local s, e = pcall(function()
		reservation = quota:Reserve(1)
	end)
	
	if not s then
		return false, "You are doing this too fast, please wait a bit before trying again."
	end
	
	s, e = pcall(function()
		reservation2 = quota2:Reserve(1)
	end)
	
	if not s then
		quota:ForgiveReservation(reservation)
		return false, "You are doing this too fast, please wait a bit before trying again."
	end
	
	local floorId
	s, e = pcall(function()
		floorId = StatusMemoryStore:GetAsync(invite)
	end)
	
	quota:FulfillReservation(reservation)
	
	if not s then
		quota2:ForgiveReservation(reservation2)
		return false, "Something went wrong retrieveing the player's status, try again later."
	end
	
	if not floorId then
		quota2:ForgiveReservation(reservation2)
		return false, "This player is not currently online, you can only visit someone's room when they are online."
	end
	
	if floorId == FloorService.FloorId then
		return false, "You are already on the right floor."
	end
	
	local dat
	s, e = pcall(function()
		dat = FloorServerMemoryStore:GetAsync(floorId)
	end)
	
	quota2:FulfillReservation(reservation2)
	
	if not s then
		return false, "Something went wrong retrieveing the floor info, try again later."
	end
	
	if not dat or not dat.AccessCode then
		return false, "Failed to retrieve server info for player's floor."
	end
	
	local toNum, fromNum = FloorNumberFromID(floorId), FloorNumberFromID(FloorService.FloorId)
	
	ElevatorService:SetupGroup({player}, function(players)
		for _, plr in players do
			ElevatorService:PlayDoorClose(plr)
			NotificationService:ShowTeleportGui(plr, APPARTMENTS_TELEPORT_IMAGE, "Ectoplasmic GHSI Appartments", "Guest")
		end
		
		local s, e = pcall(function()
			TeleportService:TeleportToPrivateServer(Places.Appartment, dat.AccessCode, players)
		end)
		if not s then
			warn("Failed to teleport player to invite target:\n"..e)
			for _, plr in players do
				plr:Kick("Teleport failed, please rejoin and try again.")
			end
		end
	end, toNum > fromNum)
	
	return true, "Please enter the elevator to get to your destination."
end

return InvitesService