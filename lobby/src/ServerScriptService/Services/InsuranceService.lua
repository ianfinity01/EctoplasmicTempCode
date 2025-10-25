--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)
local InsuranceDat = require(ReplicatedStorage.Data.Insurance)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local PlayerData = require(ReplicatedStorage.Classes.Data.PlayerData)

-- CONSTANTS
local EXPIRATION = 7*24*60*60 -- 1 week

-- SERVICE DEF
local InsuranceService = {
	Name = "InsuranceService",
	Client = {
	},
	
}

-- TYPEDEF
export type Service = typeof(InsuranceService)

function InsuranceService.KnitStart(self: Service)
	
end

function InsuranceService.Client:BuyInsurance(player: Player, tier: Enums.InsuranceTier): (boolean, string)
	if not EnumUtil.IsValid(Enums.InsuranceTier, tier) then
		return false, "Invalid tier"
	end
	
	local price = InsuranceDat[tier].Price
	if not price then
		return false, "Tier is not purchasable"
	end
	
	local pData = PlayerData.GetPlayerDataOrWait(player)
	local credits = pData:GetCredits()
	
	if credits < price then
		return false, "Cannot afford tier."
	end
	
	if pData:GetActiveInsurance() >= tier then
		return false, "You already have this tier or better."
	end
	
	pData:TakeCredits(price)
	pData:SetInsuranceTier(tier, os.time() + EXPIRATION)
	
	return true, "Success"
end

return InsuranceService