--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local SyncedValue = require(ReplicatedStorage.Classes.Util.Net.SyncedValue)

-- CONSTANTS


-- SERVICE DEF
local ChatService = {
	Name = "ChatService",
	Client = {
		NewMessage = Knit.CreateSignal(),
		NewError = Knit.CreateSignal()
	},
	RadioVals = {} :: {[Player]: SyncedValue.Class<boolean>}
}

-- TYPEDEF
export type Service = typeof(ChatService)

function ChatService.ShowPlayerError(self: Service, plr: Player, message: string)
	self.Client.NewError:Fire(plr, message)
end

function ChatService.ShowErrorAll(self: Service, message: string)
	self.Client.NewError:FireAll(message)
end

function ChatService.KnitStart(self: Service)
	for _, plr in Players:GetPlayers() do
		self:PlayerAdded(plr)
	end
	
	Players.PlayerAdded:Connect(function(plr)
		self:PlayerAdded(plr)
	end)
	Players.PlayerRemoving:Connect(function(plr)
		self:PlayerRemoved(plr)
	end)
end

function ChatService.PlayerAdded(self: Service, player: Player)
	local val = SyncedValue.new(`{player.UserId}_radio`, false, function(_, plr: Player, val: boolean)
		if plr ~= player then
			return false
		end
		return true, val
	end, function(_, plr: Player)
		return plr == player
	end)
	
	self.RadioVals[player] = val
	
	player.Chatted:Connect(function(message)
		self:_onPlayerChat(player, message)
	end)
end

function ChatService._onPlayerChat(self: Service, player: Player, message: string)
	local result = TextService:FilterStringAsync(
		message,
		player.UserId,
		Enum.TextFilterContext.PublicChat
	)
	
	for _, r in Players:GetPlayers() do
		if r == player then
			local filtered = result:GetNonChatStringForBroadcastAsync()
			self.Client.NewMessage:Fire(r, filtered, player, self:IsPlayerRadioActive(player))
			continue
		end
		local filtered = result:GetChatForUserAsync(r.UserId)
		self.Client.NewMessage:Fire(r, filtered, player, self:IsPlayerRadioActive(player))
	end
end

function ChatService.PlayerRemoved(self: Service, player: Player)
	local val = self.RadioVals[player]
	if val then
		val:Destroy()
		self.RadioVals[player] = nil
	end
end

function ChatService.IsPlayerRadioActive(self: Service, player: Player): boolean
	local val = self.RadioVals[player]
	if not val then
		return false
	end
	
	return val:Get()
end

return ChatService