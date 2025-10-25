-- created by Dandystan, message on Roblox to provide feedback

-- dependencies:
local replicatedStorage = game:GetService("ReplicatedStorage")
local starterPlayer = game:GetService("StarterPlayer")
local starterGui = game:GetService("StarterGui")
local players = game:GetService("Players")

-- data:
local localPlayer = players.LocalPlayer
local userId = localPlayer.UserId
local ignoredAddedBindable = Instance.new("BindableEvent")
local ignoredRemovedBindable = Instance.new("BindableEvent")
local playerToConnectionMap = {}
local playerToCharacterConnectionsMap = {}
local transparentClasses = {
	BasePart = true,
	Decal = true,
}
local ignoredPlayersMap = {}
local playerBlockedEvent
local playerUnBlockedEvent

-- functions:
local function addIgnored(player)
	if ignoredPlayersMap[player] ~= nil then return end
	ignoredPlayersMap[player] = true
	ignoredAddedBindable:Fire(player)
end

local function removeIgnored(player)
	if ignoredPlayersMap[player] == nil then return end
	ignoredPlayersMap[player] = nil
	ignoredRemovedBindable:Fire(player)
end

local function makeTransparent(descendant)
	if not (descendant:IsA("BasePart") or descendant:IsA("Decal")) then return end
	descendant.LocalTransparencyModifier = 1
end

local function makeOpaque(descendant)
	if not (descendant:IsA("BasePart") or descendant:IsA("Decal")) then return end
	descendant.LocalTransparencyModifier = 0
end

local function handleCharacter(player, character)
	-- clear old character connections
	for _, characterConnection in ipairs(playerToCharacterConnectionsMap[player]) do
		characterConnection:Disconnect()
	end
	-- handle making character transparent
	local characterConnections = {}
	playerToCharacterConnectionsMap[player] = characterConnections
	table.insert(characterConnections, character.DescendantAdded:Connect(makeTransparent))
	table.insert(characterConnections, character.DescendantRemoving:Connect(makeOpaque))
	for _, descendant in ipairs(character:GetDescendants()) do
		makeTransparent(descendant)
	end
	-- remove name and health
	character:WaitForChild("Humanoid").DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
end


-- main:
pcall(function()
	playerBlockedEvent = starterGui:GetCore("PlayerBlockedEvent")
	playerUnBlockedEvent = starterGui:GetCore("PlayerUnblockedEvent")
end)

ignoredAddedBindable.Event:Connect(function(player)
	playerToCharacterConnectionsMap[player] = {}
	playerToConnectionMap[player.CharacterAdded:Connect(function(character)
		handleCharacter(player, character)
	end)] = true
	local character = player.Character
	if character == nil then return end
	handleCharacter(player, character)
end)

ignoredRemovedBindable.Event:Connect(function(player)
	playerToConnectionMap[player] = nil
	-- disconnect character connections
	for _, characterConnection in ipairs(playerToCharacterConnectionsMap[player]) do
		characterConnection:Disconnect()
	end
	playerToCharacterConnectionsMap[player] = nil
	-- make character visible
	local character = player.Character
	if character == nil then return end
	for _, descendant in ipairs(character:GetDescendants()) do
		makeOpaque(descendant)
	end
	-- add name and health
	character:WaitForChild("Humanoid").DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
end)

if playerBlockedEvent then
	playerBlockedEvent.Event:Connect(function(player)
		addIgnored(player)
	end)
end

if playerUnBlockedEvent then
	playerUnBlockedEvent.Event:Connect(function(player)
		removeIgnored(player)
	end)
end

if userId > 0 then
	pcall(function()
		local blockedUserIds = starterGui:GetCore("GetBlockedUserIds")
		for _, blockedUserId in ipairs(blockedUserIds) do
			local player = players:GetPlayerByUserId(blockedUserId)
			if player ~= nil then
				addIgnored(player)
			end
		end
	end)
	
	players.PlayerAdded:Connect(function(player)
		pcall(function()
			local blockedUserIds = starterGui:GetCore("GetBlockedUserIds")
			for _, blockedUserId in ipairs(blockedUserIds) do
				local blockedPlayer = players:GetPlayerByUserId(blockedUserId)
				if blockedPlayer == player then
					addIgnored(player)
				end
			end
		end)
	end)
	
	players.PlayerRemoving:Connect(function(player)
		removeIgnored(player)
	end)
end