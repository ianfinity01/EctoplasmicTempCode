--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONSTANTS


-- SERVICE DEF
local NotificationService = {
	Name = "NotificationService",
	Client = {
		LargeNotification = Knit.CreateSignal(),
		TeleportGui = Knit.CreateSignal()
	},
	PlayerReadys = {},
	PlayerReadied = EventEmitter.new() :: EventEmitter.Class<Player>
}

-- TYPEDEF
export type Service = typeof(NotificationService)

function NotificationService.KnitStart(self: Service)
	Players.PlayerRemoving:Connect(function(plr)
		self.PlayerReadys[plr] = nil
	end)
end

function NotificationService.ShowTeleportGui(self: Service, player: Player, image: string, title: string, subtitle: string?)
	task.spawn(function()
		while not self.PlayerReadys[player] do
			self.PlayerReadied:Wait()
		end
		self.Client.TeleportGui:Fire(player, image, title, subtitle)
	end)
end

function NotificationService.ShowLargeNotification(self: Service, player: Player, title: string, description: string)
	while not self.PlayerReadys[player] do
		self.PlayerReadied:Wait()
	end
	self.Client.LargeNotification:Fire(player, title, description)
end

function NotificationService.Client:Ready(player: Player)
	NotificationService.PlayerReadys[player] = true
	NotificationService.PlayerReadied:Fire(player)
end

return NotificationService