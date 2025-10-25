--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)
local IsPointInBox = require(ReplicatedStorage.Modules.IsPointInBox)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONSTANTS
local Elevator = game.Workspace.Rooms.Hallway.Elevator
local BoundingBox = Elevator.BoundingBox

-- SERVICE DEF
local ElevatorService = {
	Name = "ElevatorService",
	Client = {
		ElevatorState = Knit.CreateProperty(false),
		Use = Knit.CreateSignal()
	},
	Config = {
		CheckInterval = 2
	},
	_groups = {} :: {Group}
}

type Group = {
	players: {Player},
	onAllIn: ({Player}) -> (),
	left: boolean
}

-- TYPEDEF
export type Service = typeof(ElevatorService)

function ElevatorService.PlayDoorClose(self: Service, player: Player)
	self.Client.Use:Fire(player)
end

function ElevatorService.KnitStart(self: Service)
	task.spawn(function()
		while task.wait(self.Config.CheckInterval) do
			local inPlayers = {}
			
			for _, player in Players:GetPlayers() do				
				local char = player.Character
				if not char then
					continue
				end
				
				local root = char:FindFirstChild("HumanoidRootPart") :: BasePart
				if not root then
					continue
				end
				
				local relative = BoundingBox.CFrame:PointToObjectSpace(root.Position)
				
				if IsPointInBox(root.Position, BoundingBox.CFrame, BoundingBox.Size) then
					table.insert(inPlayers, player)
				end
			end
			
			for _, group in self._groups do
				local allIn = true
				for _, plr in group.players do
					if not table.find(inPlayers, plr) then
						allIn = false
						break
					end
				end
				
				if allIn then
					group.left = true
					group.onAllIn(group.players)
					self:ClearGroup(group)
				end
			end
		end
	end)
end

function ElevatorService.SetupGroup(self: Service, players: {Player}, onAllIn: ({Player}) -> (), up: boolean?): Group
	for groupInd = #self._groups, 1, -1 do
		local group = self._groups[groupInd]
		for plrInd = #group.players, 1, -1 do
			if table.find(players, group.players[plrInd]) then
				table.remove(group.players, plrInd)
			end
		end
		if #group.players == 0 then
			table.remove(self._groups, groupInd)
		end
	end
	
	local group = {
		players = players,
		onAllIn = onAllIn,
		left = false
	} :: Group
	table.insert(ElevatorService._groups, group)
	
	for _, player in players do
		self.Client.ElevatorState:SetFor(player, up and 1 or -1)
	end
	
	return group
end

function ElevatorService.ClearGroup(self: Service, group: Group)
	local ind = table.find(self._groups, group)
	if not ind then
		return
	end
	
	for _, plr in group.players do
		self:ClearStatus(plr)
	end
end

function ElevatorService.ClearStatus(self: Service, player: Player)
	for groupInd = #self._groups, 1, -1 do
		local group = self._groups[groupInd]
		local plrInd = table.find(group.players, player)
		if plrInd then
			table.remove(group.players, plrInd)
		end
		if #group.players == 0 then
			table.remove(self._groups, groupInd)
		end
	end
	
	self.Client.ElevatorState:SetFor(player, nil)
end

return ElevatorService