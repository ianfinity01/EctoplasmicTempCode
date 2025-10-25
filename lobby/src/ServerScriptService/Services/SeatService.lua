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
local Inventory = require(ReplicatedStorage.Classes.Core.Inventory)

-- CONSTANTS


-- SERVICE DEF
local SeatService = {
	Name = "SeatService",
	Client = {
		UpdateNeckC1 = Knit.CreateSignal()
	},
	Sitters = {
		
	},
	Seats = {
		
	},
	SwapLocks = {
		
	},
	ReturnCFs = {
		
	},
	Anims = {
		
	},
	C1s = {
		
	},
	DeathConns = {
		
	} :: {[Player]: RBXScriptConnection}
}

-- TYPEDEF
export type Service = typeof(SeatService)

function SeatService.KnitStart(self: Service)
	Players.PlayerRemoving:Connect(function(player)
		if self.DeathConns[player] then
			self.DeathConns[player]:Disconnect()
			self.DeathConns[player] = nil
		end
		self:UnSit(player)
	end)
	
	for _, plr in Players:GetPlayers() do
		self:HandlePlayer(plr)
	end
	Players.PlayerAdded:Connect(function(plr)
		self:HandlePlayer(plr)
	end)
	
	self.Client.UpdateNeckC1:Connect(function(player: Player, c1: CFrame)
		self:SetNeckC1(player, c1)
	end)
end

function SeatService.HandlePlayer(self: Service, player: Player)
	if player.Character then
		task.spawn(function()
			self:HandleChar(player, player.Character)
		end)
	end
	player.CharacterAdded:Connect(function(char)
		self:HandleChar(player, char)
	end)
	player.CharacterRemoving:Connect(function(char)
		self:UnSit(player)
	end)
end

function SeatService.HandleChar(self: Service, player: Player, char: Model)
	if self.DeathConns[player] then
		self.DeathConns[player]:Disconnect()
		self.DeathConns[player] = nil
	end
	local humanoid = char:WaitForChild("Humanoid") :: Humanoid
	self.DeathConns[player] = humanoid.Died:Once(function()
		self.DeathConns[player] = nil
		self:UnSit(player)
	end)
end

function SeatService.IsPlayerSitting(self: Service, player: Players): boolean
	return not not self.Sitters[player]
end

function SeatService.Sit(self: Service, player: Player, seat: BasePart): boolean
	local rootAttach: Attachment = seat:FindFirstChild("RootCF") :: Attachment
	if not seat:HasTag("Seat") or not rootAttach or not ReplicatedStorage.Assets.Animations.Sitting:FindFirstChild(seat.Name) then
		return false
	end
	
	local char = player.Character
	local root: BasePart? = char and char:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid: Humanoid? = char and char:FindFirstChild("Humanoid") :: Humanoid
	local animator: Animator? = humanoid and humanoid:FindFirstChild("Animator") :: Animator
	local torso: BasePart? = char and char:FindFirstChild("Torso") :: BasePart
	local neck: Motor6D? = torso and torso:FindFirstChild("Neck") :: Motor6D
	if not root or not animator or not neck then
		return false
	end
	
	if self.Seats[seat] then
		return false
	end
	
	if self.Sitters[player] then
		return false
	end
	
	if self.SwapLocks[player] then
		return false
	end
	
	local inv = Inventory.GetExistingPlayerInventory(player)
	local lock = inv and inv:LockEmpty()
	if not inv or not lock then
		return false
	end
	
	
	local anims = ReplicatedStorage.Assets.Animations.Sitting[seat.Name]:GetChildren()
	local anim = animator:LoadAnimation(anims[math.random(1, #anims)])
	anim:Play(0)
	print("ANIM", anim.Animation.AnimationId)
	
	self.SwapLocks[player] = lock	
	self.Anims[player] = anim
	
	local oldCF = root.CFrame
	
	root.Anchored = true
	root.CFrame = rootAttach.WorldCFrame
	
	self.Seats[seat] = player
	self.Sitters[player] = seat
	self.ReturnCFs[char] = oldCF
	self.C1s[char] = neck.C1
	
	seat:SetAttribute("Taken", true)
	
	return true
end

function SeatService.UnSit(self: Service, player: Player)
	local seat = self.Sitters[player]
	
	if not seat then
		return
	end
	
	local inv = Inventory.GetExistingPlayerInventory(player)
	if not inv then
		return
	end
	
	seat:SetAttribute("Taken", false)
	
	self.Seats[seat] = nil
	self.Sitters[player] = nil
	local anim = self.Anims[player]
	self.Anims[player] = nil
	
	if self.SwapLocks[player] then
		self.SwapLocks[player]:Remove()
		self.SwapLocks[player] = nil
		inv:SetOverride(0)
	end
	
	anim:Stop(0)

	local char = player.Character
	local root: BasePart? = char and char:FindFirstChild("HumanoidRootPart") :: BasePart
	local torso: BasePart? = char and char:FindFirstChild("Torso") :: BasePart
	local neck: Motor6D? = torso and torso:FindFirstChild("Neck") :: Motor6D
	if not root or not neck then
		return
	end
	
	root.Anchored = false
	root.CFrame = self.ReturnCFs[char]
	self.ReturnCFs[char] = nil
	neck.C1 = self.C1s[char]
	self.C1s[char] = nil
end

function SeatService.Client:Sit(player, seat)
	return SeatService:Sit(player, seat)
end

function SeatService.Client:UnSit(player)
	return SeatService:UnSit(player)
end

function SeatService.SetNeckC1(self: Service, player: Player, c1: CFrame)
	local char = player.Character
	local torso: BasePart? = char and char:FindFirstChild("Torso") :: BasePart
	local neck: Motor6D? = torso and torso:FindFirstChild("Neck") :: Motor6D
	if not neck then
		return
	end
	
	if not SeatService.Sitters[player] then
		return
	end
	
	neck.C1 = c1
end

return SeatService