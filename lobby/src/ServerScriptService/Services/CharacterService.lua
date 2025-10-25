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
local SyncedValue = require(ReplicatedStorage.Classes.Util.Net.SyncedValue)

-- CONSTANTS
local PlayerCollision = script.PlayerCollision


-- SERVICE DEF
local CharacterService = {
	Name = "CharacterService",
	Client = {
	},
	Config = {
		ValidAccessoryTypes = {"FaceFrontAttachment","HairAttachment","HatAttachment","BodyFrontAttachment"},
		OuterHitboxParts = {"PlayerCollision"}
	},
	SyncedValues = {
		
	} :: {[Player]: {Sprint: SyncedValue.Class<boolean>, Crouch: SyncedValue.Class<boolean>}}
}

-- TYPEDEF
export type Service = typeof(CharacterService)

function CharacterService.KnitStart(self: Service)
	Players.PlayerAdded:Connect(function(plr)
		self:_handlePlayer(plr)
	end)
	
	for _, plr in pairs(Players:GetPlayers()) do
		self:_handlePlayer(plr)
	end
end

function CharacterService._handlePlayer(self: Service, plr: Player)
	self.SyncedValues[plr] = {
		Sprint = SyncedValue.new(
			`{plr.UserId}_sprint`,
			false,
			function(val, player, sprinting)
				return true, not not sprinting
			end,
			function(val, player)
				return plr == player
			end
		),
		Crouch = SyncedValue.new(`{plr.UserId}_crouch`,
			false,
			function(val, player, sprinting)
				return true, not not sprinting
			end,
			function(val, player)
				return plr == player
			end
		)
	}
	plr.CharacterAdded:Connect(function(char)
		self:_handleCharacter(char, plr)
	end)
	plr.CharacterAppearanceLoaded:Connect(function(char)
		self:_appearanceLoaded(char, plr)
	end)
	if plr.Character then
		self:_handleCharacter(plr.Character, plr)
		pcall(function()
			self:_appearanceLoaded(plr.Character, plr)
		end)
	end
end

function CharacterService._appearanceLoaded(self: Service, char: Model, plr: Player)
	local humanoid: Humanoid? = char:FindFirstChildWhichIsA("Humanoid")
	
	if not humanoid then
		error("Humanoid not loaded!")
	end
	
	local currentDescription: HumanoidDescription = humanoid:GetAppliedDescription()
	currentDescription.Head = 0
	currentDescription.Torso = 0
	currentDescription.LeftArm = 0
	currentDescription.RightArm = 0
	currentDescription.LeftLeg = 0
	currentDescription.RightLeg = 0
	humanoid:ApplyDescription(currentDescription)
end

function CharacterService._handleCharacter(self: Service, char: Model, plr: Player)
	char.DescendantAdded:Connect(function(d)
		self:_handleCharacterDescendant(char, plr, d)
	end)
	for i, v in pairs(char:GetDescendants()) do
		self:_handleCharacterDescendant(char, plr, v)
	end
	
	local collider = PlayerCollision:Clone()
	collider.Parent = char
	collider.HumanoidRootPart.Part0 = char:WaitForChild("HumanoidRootPart")
	
	task.spawn(function()
		local humanoid = char:WaitForChild("Humanoid") :: Humanoid
		humanoid.BreakJointsOnDeath = false
	end)
end

function CharacterService._handleCharacterDescendant(self: Service, char: Model, plr: Player, descendant: Instance)
	if descendant:IsA("Attachment") then
		if table.find(self.Config.ValidAccessoryTypes, descendant.Name) then
			return
		end
		
		local accessory = descendant:FindFirstAncestorWhichIsA("Accessory")
		if accessory then
			game.Debris:AddItem(accessory)
		end
	elseif descendant:IsA("BasePart") then
		descendant.CollisionGroup = table.find(self.Config.OuterHitboxParts, descendant.Name) and "PlayerOuter" or "PlayerInner"
	end
end

return CharacterService