--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local LocalizationService = game:GetService("LocalizationService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)
local CountryMappings = require(ReplicatedStorage.Data.CountryMappings)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONSTANTS


-- SERVICE DEF
local RegionService = {
	Name = "RegionService",
	Client = {
		Region = Knit.CreateProperty(false)
	},
	Config = {
		DefaultServerLocation = "NA"
	},
	PlayerRegions = {} :: {[Player]: string},
	RegionLoaded = EventEmitter.new() :: EventEmitter.Class<Player>
}

-- TYPEDEF
export type Service = typeof(RegionService)

function RegionService.KnitInit(self: Service)
	for _, plr in Players:GetPlayers() do
		task.spawn(self.HandlePlayer, self, plr)
	end
	
	Players.PlayerAdded:Connect(function(plr)
		self:HandlePlayer(plr)
	end)
	
	Players.PlayerRemoving:Connect(function(plr)
		task.wait()
		RegionService.PlayerRegions[plr] = nil
	end)
end

function RegionService.HandlePlayer(self: Service, plr: Player, showUnknown: boolean?)
	local plrCountry 
	local s, e = pcall(function()
		plrCountry = LocalizationService:GetCountryRegionForPlayerAsync(plr)
	end)
	if not s or not plrCountry then
		warn("Failed to retrieve country for player "..plr.Name..":\n"..e)
	end
	local region = CountryMappings[plrCountry] or "NO"
	if not showUnknown and region == "NO" then -- no continent associated
		self:SetPlayerRegion(plr, self.Config.DefaultServerLocation)
	else
		self:SetPlayerRegion(plr, region)
	end
end

function RegionService.SetPlayerRegion(self: Service, plr: Player, region: string)
	local old = RegionService.PlayerRegions[plr]
	RegionService.PlayerRegions[plr] = region
	RegionService.Client.Region:SetFor(plr, region)
	if not old then
		self.RegionLoaded:Fire(plr)
	end
end

function RegionService.GetPlayerRegionIfLoaded(self: Service, plr: Player): string?
	return RegionService.PlayerRegions[plr]
end

function RegionService.GetPlayerRegionOrDefault(self: Service, plr: Player): string?
	return RegionService.PlayerRegions[plr] or self.Config.DefaultServerLocation
end

function RegionService.GetPlayerRegionOrWait(self: Service, plr: Player): string
	while not RegionService.PlayerRegions[plr] do
		self.RegionLoaded:Wait()
	end
	
	return RegionService.PlayerRegions[plr]
end

return RegionService
