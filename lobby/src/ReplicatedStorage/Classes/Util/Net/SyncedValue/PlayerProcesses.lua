--!strict

local Processes = {}
Processes.__index = Processes
Processes.ProcessManagers = {}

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
	
	table.insert(Processes.ProcessManagers, self)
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

function Processes.Clear(self: Class, player: Player)
	if not self._myProcesses[player] then
		return
	end
	
	table.clear(self._myProcesses[player])
end

function Processes.IsPending(self: Class, player: Player)
	return self:NumProcesses(player) > 0
end

function Processes.Has(self: Class, player: Player, processId: string)
	return table.find(self:Get(player), processId)
end

function Processes.Remove(self: Class, player: Player, processId: string)
	local ind = self:Has(player, processId)
	if not ind then
		return
	end
	table.remove(self:Get(player), ind)
end

function Processes.NumProcesses(self: Class, player: Player)
	return #self:Get(player)
end

function Processes.Destroy(self: Class)
	local ind = table.find(Processes.ProcessManagers, self)
	if ind then
		table.remove(Processes.ProcessManagers, ind)
	end
end

function Processes._playerLeave(self: Class, plr: Player)
	self._myProcesses[plr] = nil
end


function manageLeave(player: Player)	
	for _, processes in Processes.ProcessManagers do
		processes:_playerLeave(player)
	end
end

game.Players.PlayerRemoving:Connect(manageLeave)

return Processes