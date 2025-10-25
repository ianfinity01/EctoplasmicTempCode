--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil = require(ReplicatedStorage.Enums.Util)
local LoadoutSlotData = require(ReplicatedStorage.Data.LoadoutSlots)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ParentClass = require(ReplicatedStorage.BaseClass)

local PlayerData = {}
PlayerData.__index = PlayerData
PlayerData.playerDatas = {}
PlayerData.DataAdded = EventEmitter.new()
setmetatable(PlayerData, ParentClass)

-- TYPEDEF
export type Class = typeof(setmetatable({}::{
	player: Player,
	_dailyStatus: {any},
	_weeklyStatus: {any},
	dirty: boolean,
	changed: EventEmitter.Class<>,
	_changeConn: EventEmitter.Connection,
	_largeTransportTickets: number,
	_massiveTransportTickets: number,
	_insuranceTier: Enums.InsuranceTier,
	_insuranceExpiration: number,
	_insuranceExpireConn: EventEmitter.Connection?,
	insuranceExpired: EventEmitter.Class<>,
	insuranceChanged: EventEmitter.Class<>,
	_credits: number,
	_premiumConn: RBXScriptConnection,
	_unrecognized: {[number]: any},
	_level: number,
	_xp: number,
	_loadoutSlots: number
}, PlayerData)) & ParentClass.Class

export type Serialization = {
	[Enums.PlayerDataKey]: any
}

function PlayerData.new(player: Player, data: Serialization): Class
	local self = setmetatable({}, PlayerData) :: Class
	self:_init(player, data)
	
	return self
end

function PlayerData.LoadData(self: Class, data: Serialization)
	self._dailyStatus = data[Enums.PlayerDataKey.DailyChallengeStatus] or {}
	self._weeklyStatus = data[Enums.PlayerDataKey.WeeklyChallengeStatus] or {}
	self._largeTransportTickets = data[Enums.PlayerDataKey.LargeTransportTickets] or 0
	self._massiveTransportTickets = data[Enums.PlayerDataKey.MassiveTransportTickets] or 0
	self._insuranceTier = data[Enums.PlayerDataKey.InsuranceTier]
	self._insuranceExpiration = data[Enums.PlayerDataKey.InsuranceExpiration]
	self._credits = data[Enums.PlayerDataKey.Credits] or 0
	self._level = data[Enums.PlayerDataKey.Level] or 0
	self._xp = data[Enums.PlayerDataKey.XP] or 0
	self._loadoutSlots = data[Enums.PlayerDataKey.LoadoutSlots] or LoadoutSlotData.FreeSlots
	
	self._unrecognized = {}
	for k, v in data do
		if not EnumUtil.IsValid(Enums.PlayerDataKey, k) then
			self._unrecognized[k] = v
		end
	end
	
	self.changed:Emit()
	self.insuranceChanged:Fire()
end

function PlayerData._init(self: Class, player: Player, data: Serialization)
	ParentClass._init(self)
	
	if PlayerData.playerDatas[player] then
		error(`Player data already exists for player {player.Name}`)
	end
	
	self.player = player
	self.changed = EventEmitter.new()
	self.insuranceExpired = EventEmitter.new()
	self.insuranceChanged = EventEmitter.new()
	self.dirty = false
	
	self:LoadData(data)
	
	self._changeConn = self.changed:Once(function()
		self.dirty = true
	end)
	self._premiumConn = self.player:GetPropertyChangedSignal("MembershipType"):Connect(function()
		self.insuranceChanged:Fire()
		if self.player.MembershipType ~= Enum.MembershipType.Premium then
			self.insuranceExpired:Fire()
		end
	end)
	PlayerData.playerDatas[player] = self
	PlayerData.DataAdded:Emit(self)
end

--[[
Makes it so this playerdata can no longer be found by GetPlayerData or similar and can be garbage collected
]]
function PlayerData.Destroy(self: Class)
	if PlayerData.playerDatas[self.player] ~= self then
		return
	end
	
	PlayerData.playerDatas[self.player] = nil
	self.changed:Destroy()
	self._changeConn:Disconnect()
	self._premiumConn:Disconnect()
	self.insuranceChanged:Destroy()
	self.insuranceExpired:Destroy()
	if self._insuranceExpireConn then
		self._insuranceExpireConn:Disconnect()
		self._insuranceExpireConn = nil
	end
end

do -- CREDITS
	function PlayerData.GetCredits(self: Class)
		return self._credits
	end
	
	function PlayerData.GiveCredits(self: Class, amount: number)
		if amount == 0 then
			return
		end
		self._credits += amount
		self.changed:Fire()
	end
	
	function PlayerData.TakeCredits(self: Class, amount: number)
		if amount == 0 then
			return
		end
		self._credits -= amount
		self.changed:Fire()
	end
end

function PlayerData.HasRobloxPremium(self: Class)
	return self.player.MembershipType == Enum.MembershipType.Premium
end

do -- INSURANCE
	function PlayerData._connInsuranceExpiration(self: Class)
		if self._insuranceExpireConn then
			self._insuranceExpireConn:Disconnect()
			self._insuranceExpireConn = nil
		end
		
		if not self:IsInsuranceActive() then
			return
		end
		
		local tier = self:GetActiveInsurance()
		
		if tier ~= Enums.InsuranceTier.Supporter then
			local expire = self._insuranceExpiration
			self._insuranceExpireConn = RunService.Heartbeat:Connect(function(dt)
				if expire <= os.time() then
					self.insuranceChanged:Fire()
					self.insuranceExpired:Fire()
					if self._insuranceExpireConn then
						self._insuranceExpireConn:Disconnect()
						self._insuranceExpireConn = nil
					end
				end
			end)
		end
	end
	
	function PlayerData.GetActiveInsurance(self: Class): Enums.InsuranceTier?
		if not self:IsInsuranceActive() then
			return nil
		end
		
		local nonPremInsurance = self:GetActiveNonPremiumInsurance()
		
		if not self:HasRobloxPremium() then
			return nonPremInsurance
		else
			if not nonPremInsurance then
				return Enums.InsuranceTier.Supporter
			else
				return math.max(nonPremInsurance, Enums.InsuranceTier.Supporter)
			end
		end
	end
	function PlayerData.GetActiveNonPremiumInsurance(self: Class): Enums.InsuranceTier?
		if not self:IsNonPremiumInsuranceActive() then
			return nil
		end

		return self._insuranceTier
	end
	
	function PlayerData.GetInsuranceExpiration(self: Class): number?
		if not self:IsInsuranceActive() then
			return nil
		end

		return self._insuranceExpiration
	end
	
	function PlayerData.IsInsuranceActive(self: Class): boolean
		if self:HasRobloxPremium() then
			return true
		end
		
		return self:IsNonPremiumInsuranceActive()
	end
	
	function PlayerData.IsNonPremiumInsuranceActive(self: Class): boolean
		if not self._insuranceTier or not self._insuranceExpiration then
			return false
		end

		if self._insuranceExpiration <= os.time() then
			return false
		end

		return true
	end
	
	function PlayerData.SetInsuranceTier(self: Class, tier: Enums.InsuranceTier, expiration: number)
		if expiration <= os.time() then
			error("Tried to set Insurrance Tier to an expiration that has already passed.")
		end
		
		if tier == Enums.InsuranceTier.Supporter then
			error("Cannot Set Insurance Tier to Supporter.")
		end
		
		self._insuranceExpiration = expiration
		self._insuranceTier = tier
		self.changed:Fire()
		self.insuranceChanged:Fire()
		self:_connInsuranceExpiration()
	end
end

do -- TRANSPORT TICKETS
	function PlayerData.IsTransportTicketAvailable(self: Class, massive: boolean)
		return (if massive then self._massiveTransportTickets else self._largeTransportTickets) > 0
	end
	
	function PlayerData.UseTransportTicket(self: Class, massive: boolean)
		if not self:IsTransportTicketAvailable(massive) then
			error("No ticket available!")
		end
		if massive then
			self._massiveTransportTickets -= 1
		else
			self._largeTransportTickets -= 1
		end
		self.changed:Emit()
	end
	
	function PlayerData.AwardTransportTicket(self: Class, massive: boolean)
		if massive then
			self._massiveTransportTickets += 1
		else
			self._largeTransportTickets += 1
		end
		self.changed:Emit()
	end
end

do -- DAILY AND WEEKLY CHALLENGES
	function PlayerData.GetDailyCompleted(self: Class, seed: number): boolean
		if self._dailyStatus[1] == seed then
			return self._dailyStatus[3]
		end
		return false
	end

	function PlayerData.GetDailyUsedAttempts(self: Class, seed: number): number
		if self._dailyStatus[1] == seed then
			return self._dailyStatus[2]
		end
		return 0
	end

	function PlayerData.UseDailyAttempt(self: Class, seed: number)
		if self._dailyStatus[1] == seed then
			self._dailyStatus[2] += 1
		else
			self._dailyStatus = {seed, 1, false}
		end
		self.changed:Emit()
	end

	function PlayerData.CompleteDaily(self: Class, seed: number)
		if self._dailyStatus[1] == seed then
			self._dailyStatus[3] = true
		else
			self._dailyStatus = {seed, 0, true}
		end
		self.changed:Emit()
	end

	function PlayerData.GetWeeklyCompleted(self: Class, seed: number): boolean
		if self._weeklyStatus[1] == seed then
			return self._weeklyStatus[3]
		end
		return false
	end

	function PlayerData.GetWeeklyUsedAttempts(self: Class, seed: number): number
		if self._weeklyStatus[1] == seed then
			return self._weeklyStatus[2]
		end
		return 0
	end

	function PlayerData.UseWeeklyAttempt(self: Class, seed: number)
		if self._weeklyStatus[1] == seed then
			self._weeklyStatus[2] += 1
		else
			self._weeklyStatus = {seed, 1, false}
		end
		self.changed:Emit()
	end

	function PlayerData.CompleteWeekly(self: Class, seed: number)
		if self._weeklyStatus[1] == seed then
			self._weeklyStatus[3] = true
		else
			self._weeklyStatus = {seed, 0, true}
		end
		self.changed:Emit()
	end
end

do -- XP AND LEVELLING
	function PlayerData.GetLevel(self: Class): number
		return self._level
	end
	
	function PlayerData.GetXP(self: Class): number
		return self._xp
	end
	
	function PlayerData.AwardXP(self: Class, amount: number)
		self._xp += amount
		self:_updateXP()
		self.changed:Fire()
	end
	
	function PlayerData._updateXP(self: Class)
		while self._xp >= self:GetXPToNextLevel() do
			self._xp -= self:GetXPToNextLevel()
			self._level += 1
		end
	end
	
	function PlayerData.GetXPToNextLevel(self: Class): number
		return self._level * 200 + 500
	end
end

do -- LOADOUT SLOTS
	function PlayerData.GetLoadoutSlots(self: Class): number
		return self._loadoutSlots
	end
	
	function PlayerData.AwardLoadoutSlot(self: Class): boolean
		if self:GetLoadoutSlots() >= LoadoutSlotData.MaxSlots then
			return false
		end
		
		self._loadoutSlots += 1
		self.changed:Fire()
		
		return true
	end
end

--[[
Returns: PlayerDataSerialization (a static JSON friendly version of this playerdata object)
]]
function PlayerData.Serialize(self: Class): Serialization
	local ret = {
		[Enums.PlayerDataKey.DailyChallengeStatus] = self._dailyStatus,
		[Enums.PlayerDataKey.WeeklyChallengeStatus] = self._weeklyStatus,
		[Enums.PlayerDataKey.LargeTransportTickets] = self._largeTransportTickets,
		[Enums.PlayerDataKey.MassiveTransportTickets] = self._massiveTransportTickets,
		[Enums.PlayerDataKey.InsuranceTier] = self._insuranceTier,
		[Enums.PlayerDataKey.InsuranceExpiration] = self._insuranceExpiration,
		[Enums.PlayerDataKey.Credits] = self._credits,
		[Enums.PlayerDataKey.XP] = self._xp,
		[Enums.PlayerDataKey.Level] = self._level,
		[Enums.PlayerDataKey.LoadoutSlots] = self._loadoutSlots
	} :: {[number]: any}
	
	for k, v in self._unrecognized do
		ret[k] = v
	end
	
	return ret
end

--[[
Parameters: Player (the player to get the player data of)
Returns: PlayerData? (the player's player data if it has been created yet)
]]
function PlayerData.GetPlayerData(player: Player): Class?
	return PlayerData.playerDatas[player]
end

--[[
Parameters: Player (the player to get the player data of)
Returns: PlayerData (the player's player data (will wait until it has been created if it has not been already))
]]
function PlayerData.GetPlayerDataOrWait(player: Player): Class
	while not PlayerData.GetPlayerData(player) do
		PlayerData.DataAdded:Wait()
	end
	
	return PlayerData.GetPlayerData(player) :: Class
end

return PlayerData