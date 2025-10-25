--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)
local Purchases = require(ReplicatedStorage.Data.Purchases)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONSTANTS
local purchaseHistoryStore = DataStoreService:GetDataStore("PurchaseHistory")

-- KNIT SERVICES
local QuotaService = require(ServerScriptService.Services.QuotaService)

-- SERVICE DEF
local PurchaseService = {
	Name = "PurchaseService",
	Client = {

	},
}

for gamePassName, dat in Purchases.Gamepasses do
	PurchaseService.Client[tostring(dat.Id)] = Knit.CreateProperty(false)
end

-- TYPEDEF
export type Service = typeof(PurchaseService)

function PurchaseService.KnitStart(self: Service)
	MarketplaceService.ProcessReceipt = function(receiptInfo)
		self:ProcessReceipt(receiptInfo)
	end
	
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, gamePassId: number, wasPurchased: boolean)
		if wasPurchased then
			PurchaseService.Client[tostring(gamePassId)]:SetFor(player, true)
		end
	end)
	
	for _, player in Players:GetPlayers() do
		task.spawn(function()
			self:PlayerJoined(player)
		end)
	end
	
	Players.PlayerAdded:Connect(function(plr)
		self:PlayerJoined(plr)
	end)
end

function PurchaseService.PlayerJoined(self: Service, plr: Player)
	for gamePassName, dat in Purchases.Gamepasses do
		task.spawn(function()
			local owned = false
			local s, e = pcall(function()
				MarketplaceService:UserOwnsGamePassAsync(plr.UserId, dat.Id)
			end)
			if not s then
				warn("Error trying to get gamepass owned:\n"..e)
			end
			self.Client[tostring(dat.Id)]:SetFor(plr, owned)
		end)
	end
end

function PurchaseService.ProcessReceipt(self: Service, receiptInfo)
	-- Determine if the product was already granted by checking the data store
	local playerProductKey = receiptInfo.PlayerId .. "_" .. receiptInfo.PurchaseId
	local purchased = false
	
	local getQuota = QuotaService:GetServerQuota(Enums.ServerQuota.GetPurchases)
	local updateQuota = QuotaService:GetServerQuota(Enums.ServerQuota.UpdatePurchasesCombined)
	
	local getReservation, updateReservation
	local s, e = pcall(function()
		getReservation = getQuota:Reserve(1)
	end)
	
	if not s then
		error("Cannot reserve get quota for datastore:"..e)
	end
	
	s, e = pcall(function()
		updateReservation = updateQuota:Reserve(1)
	end)

	if not s then
		getQuota:ForgiveReservation(getReservation)
		error("Cannot reserve update quota for datastore:"..e)
	end
	
	local success, result, errorMessage

	success, errorMessage = pcall(function()
		purchased = purchaseHistoryStore:GetAsync(playerProductKey)
	end)
	
	getQuota:FulfillReservation(getReservation)
	
	-- If purchase was recorded, the product was already granted
	if success and purchased then
		updateQuota:ForgiveReservation(updateReservation)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	elseif not success then
		updateQuota:ForgiveReservation(updateReservation)
		error("Data store error:" .. errorMessage)
	end

	-- Determine if the product was already granted by checking the data store  
	local playerProductKey = receiptInfo.PlayerId .. "_" .. receiptInfo.PurchaseId

	local success, isPurchaseRecorded = pcall(function()
		return purchaseHistoryStore:UpdateAsync(playerProductKey, function(alreadyPurchased): boolean?
			if alreadyPurchased then
				return true
			end

			-- Find the player who made the purchase in the server
			local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
			if not player then
				return nil
			end

			local handler = Purchases:GetProductById(receiptInfo.ProductId)
			
			if not handler then
				error("No code ready for purchases with id "..receiptInfo.ProductId)
				return nil
			end

			local success, result = pcall(handler.OnPurchase, player, receiptInfo)
			-- If granting the product failed, do NOT record the purchase in datastores.
			if not success or not result then
				error("Failed to process a product purchase for ProductId: " .. tostring(receiptInfo.ProductId) .. " Player: " .. tostring(player) .. " Error: " .. tostring(result))
				return nil
			end

			-- Record the transcation in purchaseHistoryStore.
			return true
		end)
	end)
	
	updateQuota:FulfillReservation(updateReservation)

	if not success then
		error("Failed to process receipt due to data store error.")
		return Enum.ProductPurchaseDecision.NotProcessedYet
	elseif isPurchaseRecorded == nil then
		-- Didn't update the value in data store.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	else	
		-- IMPORTANT: Tell Roblox that the game successfully handled the purchase
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
end

return PurchaseService