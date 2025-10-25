--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Inventory = require(ReplicatedStorage.Classes.Core.Inventory)

-- KNIT SERVICES
local NotificationService = require(ServerScriptService.Services.NotificationService)
local SeatService = require(ServerScriptService.Services.SeatService)

-- CONSTANTS


-- SERVICE DEF
local CaffineService = {
	Name = "CaffineService",
	Client = {
		Caffination = Knit.CreateProperty(0)
	}, 
	Config = {
		MinCaf = 0.08,
		MaxCaf = 0.09,
		HeartattackDelay = 6,
		PassiveCaffinationDecrease = 0.002,
		SittingCaffinationDecrease = 0.033,
		CaffinationUpdateInterval = 0.25
	},
	HeartattackTimes = {
		
	} :: {[Player]: number}
}

-- TYPEDEF
export type Service = typeof(CaffineService)

function CaffineService.KnitStart(self: Service)
	RunService.Heartbeat:Connect(function(dt)
		for _, player in Players:GetPlayers() do
			if self.Client.Caffination:GetFor(player) >= 1 then
				if not self.HeartattackTimes[player] then
					self.HeartattackTimes[player] = dt
				else
					self.HeartattackTimes[player] += dt
				end
				
				if self.HeartattackTimes[player] >= self.Config.HeartattackDelay then
					self:HeartAttack(player)					
				end
			else
				self.HeartattackTimes[player] = 0
			end
		end
	end)
	
	Players.PlayerRemoving:Connect(function(plr)
		self.HeartattackTimes[plr] = nil
	end)
	
	task.spawn(function()
		while task.wait(self.Config.CaffinationUpdateInterval) do
			for _, plr in Players:GetPlayers() do
				local caf = self.Client.Caffination:GetFor(plr)
				if caf <= 0 then
					continue
				end
				
				local decrease = SeatService:IsPlayerSitting(plr) and self.Config.SittingCaffinationDecrease or self.Config.PassiveCaffinationDecrease
				self.Client.Caffination:SetFor(plr, math.max(0, caf - self.Config.CaffinationUpdateInterval*decrease))
			end
		end
	end)
end

function CaffineService.HeartAttack(self: Service, player: Player)
	self.HeartattackTimes[player] = 0
	self.Client.Caffination:SetFor(player, 0)
	
	NotificationService:ShowLargeNotification(player, "HEARTATTACK", "You drank too much coffee which raised your heartrate to unsafe levels and gave you a heartattack. You are just now returning from the medical ward.")
	local character = player.Character
	if not character then
		return
	end
	
	local inv = Inventory.GetExistingPlayerInventory(player)
	if inv then
		inv:DropAll()
	end
	
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	root.CFrame = game.Workspace.SpawnLocation.CFrame + Vector3.yAxis * 3
end

function CaffineService.IncreaseCaffination(self: Service, player: Player)
	local caf = math.random()*(self.Config.MaxCaf - self.Config.MinCaf) + self.Config.MinCaf
	self.Client.Caffination:SetFor(player, self.Client.Caffination:GetFor(player) + caf)
	
	
end

return CaffineService