--!strict
if game["Run Service"]:IsClient() then
	error("Only require PlayerProcesses on the server")
end

local Processes = {}
Processes.__index = Processes
Processes.players = {} :: {Player}

-- TYPEDEF
export type Class = typeof(setmetatable({}::{
	_myProcesses: {[Player]: {string}}
}, Processes))

function Processes.new(): Class
	local self = setmetatable({}, Processes) :: Class
	self:_init()
	
	return self
end

function Processes._init(self: Class)
	self._myProcesses = {}
end

function Processes.Get(self: Class, player: Player)
	if not self._myProcesses[player] then
		self._myProcesses[player] = {}
	end

	return self._myProcesses[player]
end

function Processes.Set(self: Class, player: Player, processes: {string})
	self._myProcesses[player] = processes
end

function Processes.Add(self: Class, player: Player, processId: string)
	table.insert(self:Get(player), processId)
end

function Processes.has(self: Class, player: Player, processId: string)
	return table.find(self:Get(player), processId)
end

function Processes.Remove(self: Class, player: Player, processId: string)
	local ind = self:has(player, processId)
	if not ind then
		return
	end
	table.remove(self:Get(player), ind)
end

function Processes.AddAll(self: Class, processId: string)
	for _, player in Processes.players do
		self:Add(player, processId)
	end
end

function Processes.NumProcesses(self: Class, player: Player)
	return #self:Get(player)
end

function managePlayer(player: Player)
	while not player:GetAttribute("_syncedValuesReady") do
		wait()
	end

	if not table.find(Processes.players, player) then
		table.insert(Processes.players, player)
	end
end

function manageLeave(player: Player)
	local ind = table.find(Processes.players, player)
	if not ind then
		return
	end
	table.remove(Processes.players, ind)
end

game.Players.PlayerAdded:Connect(managePlayer)
for _, plr in pairs(game.Players:GetPlayers()) do
	managePlayer(plr)
end

game.Players.PlayerRemoving:Connect(manageLeave)

return Processes