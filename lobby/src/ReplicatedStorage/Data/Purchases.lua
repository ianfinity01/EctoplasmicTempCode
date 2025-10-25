--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local PlayerData = require(ReplicatedStorage.Classes.Data.PlayerData)

type ProductDat = {
	Id: number,
	OnPurchase: (Player, any) -> (boolean)
}
type GamepassDat = {
	Id: number
}

local purchases = {
	Gamepasses = {
		EctOSPremium = {
			Id = 843277662
		}
	} :: {[string]: GamepassDat},
	Products = {
		LargeTransportTicket = { -- LARGE TRANSPORT TICKET
			Id = 1856975514,
			OnPurchase = function(plr: Player, receiptInfo)
				local pData = PlayerData.GetPlayerData(plr)
				
				if not pData then
					return false
				end
				
				pData:AwardTransportTicket(false)
				
				return true
			end,
		},
		MassiveTransportTicket = { -- MASSIVE TRANSPORT TICKET
			Id = 1856975700,
			OnPurchase = function(plr: Player, receiptInfo)
				local pData = PlayerData.GetPlayerData(plr)

				if not pData then
					return false
				end

				pData:AwardTransportTicket(true)

				return true
			end,
		},
		ExtraLoadoutSlot = {
			Id = 1900129070,
			OnPurchase = function(plr: Player, receiptInfo)
				local pData = PlayerData.GetPlayerData(plr)

				if not pData then
					return false
				end

				pData:AwardLoadoutSlot()

				return true
			end,
		}
	} :: {[string]: ProductDat}
}

function purchases:GetProductById(id: number): ProductDat?
	for name, dat in purchases.Products do
		if dat.Id == id then
			return dat
		end
	end
	
	return nil
end


function purchases:GetGamepassById(id: number): GamepassDat?
	for name, dat in purchases.Gamepasses do
		if dat.Id == id then
			return dat
		end
	end

	return nil
end


return purchases