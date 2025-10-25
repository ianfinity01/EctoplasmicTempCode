--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService('RunService')
local ContentProvider = game:GetService("ContentProvider")
local StarterPlayer = game:GetService("StarterPlayer")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Enums = require(ReplicatedStorage.Enums)
local PlayFootstep = require(ReplicatedStorage.Modules.PlayFootstep)

-- CLASSES
local KeyBind = require(ReplicatedStorage.Classes.Core.KeyBind)
local Settings = require(ReplicatedStorage.Classes.Data.Settings)
local WalkBobble = require(ReplicatedStorage.Classes.CameraOffsetters.WalkBobble)
local SyncedValue = require(ReplicatedStorage.Classes.Util.Net.SyncedValue)
local ModifierManager = require(ReplicatedStorage.Classes.Util.ModifierManager)
local Speaker = require(ReplicatedStorage.Classes.Map.Speaker)
local LockManager = require(ReplicatedStorage.Classes.Util.LockManagerLite)

-- CONSTANTS
local player = Players.LocalPlayer
local Assets = ReplicatedStorage.Assets
local AnimsF = Assets.Animations
local MovementAnims = AnimsF.Movement
local ALWAYS_CROUCH_TOGGLE = true

-- CONTROLLERS
local KeyBindController = require(ReplicatedStorage.Controllers.KeyBindController)
local CameraController = require(ReplicatedStorage.Controllers.CameraController)
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)

-- INITIALIZATION
local speedManager = ModifierManager.new(StarterPlayer.CharacterWalkSpeed)

-- CONTROLLER DEF
local MovementController = {
	Name = "MovementController",
	Config = {
		AccelerationExp = 50,
		Deceleration = 100,
		BackwardMultiplier = 0.75,
		MaxForce = 100000,
		StaminaRequirement = 0.25,
		StaminaUseSpeed = 1/7,
		StaminaRegenDelay = 2,
		StaminaRegenSpeed = 1/10,
		SprintSpeedMultiplier = 1.5,
		CrouchSpeedMultiplier = 0.6,
		AnimationInterpTime = 0.5,
		AnimUpdateInterval = 0.1,
		WallDetectDist = 0.05,
		DownVel = 0 --1
	},
	_humanoid = nil :: Humanoid?,
	_char = nil :: Model?,
	_root = nil :: BasePart?,
	_mainAttach = nil :: Attachment?,
	_alignOrientation = nil :: AlignOrientation?,
	_orientationAttach = nil :: Attachment?,
	_velocity = nil :: LinearVelocity?,
	_anims = nil :: anims?,
	_animUpdateTimer = 0,
	movementEnabled = true,
	currentSpeed = 0,
	relativeMoveDirection = Vector3.zero,
	lastNonZeroMoveDir = Vector3.new(0, 0, 1),
	sprinting = SyncedValue.new(`{player.UserId}_sprint`,
		false,
		function(val, plr, sprinting)
			return true, not not sprinting
		end,
		function(val, plr)
			return plr == player
		end
	),
	crouching = SyncedValue.new(`{player.UserId}_crouch`,
		false,
		function(val, plr, sprinting)
			return true, not not sprinting
		end,
		function(val, plr)
			return plr == player
		end
	),
	stamina = 1,
	delayTime = 0,
	globalAnimWeight = 0,
	animInterpPos = 1,
	speed = speedManager,
	speedModif = speedManager:AddModifier(1, Enums.ModifierType.Multiply),
	directionModif = speedManager:AddModifier(1, Enums.ModifierType.Multiply),
	speaker = nil :: Speaker.Class?,
	_lastSpeed = nil :: number?,
	locks = LockManager.new()
}

-- TYPE DEF
type anims = {
	Idle: AnimationTrack,
	WalkForward: AnimationTrack,
	WalkBackward: AnimationTrack,
	WalkLeft: AnimationTrack,
	WalkRight: AnimationTrack,
	SprintForward: AnimationTrack,
	SprintBackward: AnimationTrack,
	SprintRight: AnimationTrack,
	SprintLeft: AnimationTrack,
	Crouch: AnimationTrack,
	CrouchLeft: AnimationTrack,
	CrouchRight: AnimationTrack,
	CrouchForward: AnimationTrack,
	CrouchBackward: AnimationTrack
}

export type Controller = typeof(MovementController) & {
	forwardBind: KeyBind.Class,
	leftBind: KeyBind.Class,
	backBind: KeyBind.Class,
	rightBind: KeyBind.Class,
	sprintBind: KeyBind.Class,
	crouchBind: KeyBind.Class,
	_settings: Settings.Class,
	_footstepService: Knit.ClientService
}

function MovementController.KnitStart(self: Controller)
	local s,e = pcall(function()
		ContentProvider:PreloadAsync({
			MovementAnims.Crouch,
			MovementAnims.CrouchLeft,
			MovementAnims.CrouchRight,
			MovementAnims.CrouchBackward,
			MovementAnims.CrouchForward,
			MovementAnims.Idle,
			MovementAnims.SprintLeft,
			MovementAnims.SprintForward,
			MovementAnims.SprintBackward,
			MovementAnims.SprintRight,
			MovementAnims.WalkLeft,
			MovementAnims.WalkForward,
			MovementAnims.WalkBackward,
			MovementAnims.WalkLeft,
			MovementAnims.WalkRight
		})
	end)
	
	self._footstepService = Knit.GetService("FootstepService")
	
	local char = player.Character
	if char then
		self:SetupCharacter(char)
	end
	
	player.CharacterAdded:Connect(function(char)
		self:SetupCharacter(char)
	end)
	
	player.CharacterRemoving:Connect(function(char)
		self:RemoveCharacter(char)
	end)

	self.forwardBind = KeyBindController:GetKeybind(Enums.KeyBind.MoveForward)
	self.leftBind = KeyBindController:GetKeybind(Enums.KeyBind.MoveLeft)
	self.backBind = KeyBindController:GetKeybind(Enums.KeyBind.MoveBackward)
	self.rightBind = KeyBindController:GetKeybind(Enums.KeyBind.MoveRight)
	self.sprintBind = KeyBindController:GetKeybind(Enums.KeyBind.Sprint)
	self.crouchBind = KeyBindController:GetKeybind(Enums.KeyBind.Crouch)
	self._settings = SettingsController:GetSettings()
	
	self.sprintBind.pressed:Connect(function()
		if not self._char then
			return
		end
		
		if self.stamina < self.Config.StaminaRequirement then
			return
		end
		self.sprinting:Set(true)
	end)
	self.sprintBind.released:Connect(function()
		if not self.sprinting:Get() then
			return
		end
		self.sprinting:Set(false)
		self.delayTime = self.Config.StaminaRegenDelay
	end)
	
	self.crouchBind.pressed:Connect(function()
		if not self._char then
			return
		end
		
		if self._settings:Get(Enums.SettingsKey.ToggleCrouch) or ALWAYS_CROUCH_TOGGLE then
			self.crouching:Set(not self.crouching:Get())
		else
			self.crouching:Set(true)
		end
	end)
	self.crouchBind.released:Connect(function()
		if self._settings:Get(Enums.SettingsKey.ToggleCrouch) or ALWAYS_CROUCH_TOGGLE then
			return
		end
		self.crouching:Set(false)
	end)
	
	self.crouching.changed:Connect(function(val)
		if self._char then
			self._char:SetAttribute("Crouching", val)
		end
	end)
	self.sprinting.changed:Connect(function(val)
		if self._char then
			self._char:SetAttribute("Sprinting", val)
		end
	end)
	
	RunService.PreSimulation:Connect(function(dt: number)
		self:UpdateStamina(dt)
		self:PreSimulation(dt)
		self:UpdateAnimations(dt)
	end)
	
	task.spawn(function()
		repeat wait() until CameraController.MainCameraBobble
		
		CameraController.MainCameraBobble.stepped:Connect(function()
			self:PlayFootstep()
		end)
	end)
end

function MovementController.PlayFootstep(self: Controller)
	if not self.speaker then
		return
	end

	local char = player.Character
	if not char then
		return
	end

	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	local attach = root:FindFirstChild("FootstepAttachment")
	if not attach then
		return
	end

	local player = PlayFootstep(player, self.currentSpeed, attach)
	if not player then
		return
	end

	self.speaker:AddInput(player)
	player:Play()
	player.Ended:Once(function()
		task.wait()
		player:Destroy()
	end)
end

function MovementController.UpdateAnimations(self: Controller, deltaTime: number)
	if not self._anims then
		return
	end
	
	if self.relativeMoveDirection == Vector3.zero or self.currentSpeed == 0 then
		self.globalAnimWeight = math.max(0, self.globalAnimWeight - deltaTime / self.Config.AnimationInterpTime)
	else
		self.globalAnimWeight = math.min(1, self.globalAnimWeight + deltaTime / self.Config.AnimationInterpTime)
	end
	
	if self.crouching:Get() then
		self.animInterpPos = math.max(-1, self.animInterpPos - deltaTime / self.Config.AnimationInterpTime)
	elseif self.sprinting:Get() then
		self.animInterpPos = math.min(1, self.animInterpPos + deltaTime / self.Config.AnimationInterpTime)
	elseif self.animInterpPos > 0 then
		self.animInterpPos = math.max(0, self.animInterpPos - deltaTime / self.Config.AnimationInterpTime)
	elseif self.animInterpPos < 0  then
		self.animInterpPos = math.min(0, self.animInterpPos + deltaTime / self.Config.AnimationInterpTime)
	end
	
	self._animUpdateTimer += deltaTime
	if self._animUpdateTimer >= self.Config.AnimUpdateInterval then
		self._animUpdateTimer = 0
	else
		return
	end
	
	local regularWeight
	local sprintWeight
	local crouchWeight
	if self.animInterpPos >= 0 then
		regularWeight = 1 - self.animInterpPos
		sprintWeight = self.animInterpPos
		crouchWeight = 0
		self._anims.Idle:Play(0, 1)
		self._anims.Crouch:Stop(0)
	else
		regularWeight = self.animInterpPos + 1
		crouchWeight = -self.animInterpPos
		sprintWeight = 0
		self._anims.Idle:Play(0, regularWeight)
		self._anims.Crouch:Play(0, crouchWeight)
	end
	
	local forwardWeight = math.max(0, self.lastNonZeroMoveDir.Z)
	local backwardWeight = -math.min(0, self.lastNonZeroMoveDir.Z)
	local rightWeight = math.max(0, self.lastNonZeroMoveDir.X)
	local leftWeight = -math.min(0, self.lastNonZeroMoveDir.X)


	local animSpeed = (math.max(WalkBobble.Config.MinWalkspeed, self.currentSpeed) * WalkBobble.Config.SpeedScale)/(2*WalkBobble.Config.StepT)
	
	self:_updateAnim(self._anims.CrouchForward, crouchWeight*forwardWeight*self.globalAnimWeight, animSpeed)
	self:_updateAnim(self._anims.CrouchBackward, crouchWeight*backwardWeight*self.globalAnimWeight, animSpeed)
	self:_updateAnim(self._anims.CrouchLeft, crouchWeight*leftWeight*self.globalAnimWeight, animSpeed)
	self:_updateAnim(self._anims.CrouchRight, crouchWeight*rightWeight*self.globalAnimWeight, animSpeed)
	
	self:_updateAnim(self._anims.WalkForward, regularWeight*forwardWeight*self.globalAnimWeight, animSpeed)
	self:_updateAnim(self._anims.WalkBackward, regularWeight*backwardWeight*self.globalAnimWeight, animSpeed)
	self:_updateAnim(self._anims.WalkLeft, regularWeight*leftWeight*self.globalAnimWeight, animSpeed)
	self:_updateAnim(self._anims.WalkRight, regularWeight*rightWeight*self.globalAnimWeight, animSpeed)
	
	self:_updateAnim(self._anims.SprintForward, sprintWeight*forwardWeight*self.globalAnimWeight, animSpeed)
	self:_updateAnim(self._anims.SprintBackward, sprintWeight*backwardWeight*self.globalAnimWeight, animSpeed)
	self:_updateAnim(self._anims.SprintLeft, sprintWeight*leftWeight*self.globalAnimWeight, animSpeed)
	self:_updateAnim(self._anims.SprintRight, sprintWeight*rightWeight*self.globalAnimWeight, animSpeed)
end

function MovementController._updateAnim(self: Controller, anim: AnimationTrack, weight: number, speed: number)
	if weight == 0 then
		if anim.IsPlaying then
			anim:Stop(0)
		end
	else
		if not anim.IsPlaying then
			anim:Play(0, weight, speed)
		else
			anim:AdjustWeight(weight, 0)
			anim:AdjustSpeed(speed)
		end
	end
end

function MovementController.UpdateStamina(self: Controller, deltaTime: number)
	self.delayTime = math.max(0, self.delayTime - deltaTime)

	if self.sprinting:Get() and self.relativeMoveDirection ~= Vector3.zero then
		self.stamina = math.max(0, self.stamina - deltaTime * self.Config.StaminaUseSpeed)
		if self.stamina == 0 then
			self.sprinting:Set(false)
		end
	end

	if self.delayTime == 0 and not self.sprinting:Get() then
		self.stamina = math.min(1, self.stamina + deltaTime * self.Config.StaminaRegenSpeed)
	end
end

function MovementController.CalculateSpeedMultiplier(self: Controller): number
	local mult = 1
	if self.sprinting:Get() then
		mult *= self.Config.SprintSpeedMultiplier
	end
	if self.crouching:Get() then
		mult *= self.Config.CrouchSpeedMultiplier
	end
	return mult
end

function MovementController.PreSimulation(self: Controller, deltaTime: number)
	if not (self._char and self._humanoid and self._root and self._mainAttach and self._alignOrientation and self._orientationAttach and self._velocity) then
		return
	end
	
	self._orientationAttach.Orientation = Vector3.new(0, CameraController.MainCamera.xRot, 0)
	self.speedModif:SetValue(self:CalculateSpeedMultiplier())
	
	if self.locks:Get() then
		self.currentSpeed = 0
		self._humanoid:SetAttribute("MovementSpeed", 0)
		self._velocity.VectorVelocity = Vector3.zero
		self.relativeMoveDirection = Vector3.zero
		self.directionModif:SetValue(1)
		return
	end
	
	local dir = Vector3.zero
	if CameraController.CurrentCamera == CameraController.MainCamera then
		if self.forwardBind:IsDown() then
			dir += Vector3.new(0, 0, 1)
		end
		if self.leftBind:IsDown() then
			dir += Vector3.new(-1, 0, 0)
		end
		if self.backBind:IsDown() then
			dir += Vector3.new(0, 0, -1)
		end
		if self.rightBind:IsDown() then
			dir += Vector3.new(1, 0, 0)
		end
	end
	
	if dir == Vector3.zero then
		self.directionModif:SetValue(1)
		self.currentSpeed = math.max(0, self.currentSpeed - MovementController.Config.Deceleration*deltaTime)
		if self.currentSpeed == 0 then
			self.relativeMoveDirection = Vector3.zero
		end
	else
		dir = dir.Unit
		local angle = math.deg(math.acos(dir:Dot(Vector3.zAxis)))
		self.directionModif:SetValue((MovementController.Config.BackwardMultiplier - 1)*(angle/180) + 1)
		
		local maxSpeed = self.speed:GetValue()
		self.lastNonZeroMoveDir = dir
		self.relativeMoveDirection = dir
		if self.currentSpeed > maxSpeed then
			self.currentSpeed = math.max(maxSpeed, self.currentSpeed - MovementController.Config.Deceleration*deltaTime)
		elseif self.currentSpeed < maxSpeed then
			local alpha = 1 - math.exp(-deltaTime*MovementController.Config.AccelerationExp/(maxSpeed))
			self.currentSpeed = (maxSpeed - self.currentSpeed)*(alpha) + self.currentSpeed
		end
		
	end

	self._humanoid:SetAttribute("MovementSpeed", self.currentSpeed)
	
	local hitbox = self._velocity.Parent
	if self.relativeMoveDirection ~= Vector3.zero and  self.currentSpeed ~= 0 and hitbox and hitbox:IsA("BasePart") then
		local vel = hitbox.CFrame:VectorToWorldSpace(self.currentSpeed * (self.relativeMoveDirection * Vector3.new(1, 0, -1)))
		
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = if self._char then {self._char} else {}
		params.IgnoreWater = true
		params.RespectCanCollide = true
		local castResult = game.Workspace:Shapecast(hitbox, vel.Unit * self.Config.WallDetectDist, params)
		
		if castResult then
			local noMove = -(castResult.Position - hitbox.Position)*Vector3.new(1,0,1)
			local projection = vel:Dot(noMove)*noMove/(noMove.X * noMove.X + noMove.Y * noMove.Y + noMove.Z * noMove.Z)
			vel -= projection -- only the perpendicular component
		end
		
		self._velocity.VectorVelocity = vel - Vector3.yAxis*self.Config.DownVel
	else
		self._velocity.VectorVelocity = Vector3.zero
	end
	
	
	if self._lastSpeed ~= self.currentSpeed then
		self._lastSpeed = self.currentSpeed
		self._footstepService.SpeedChanged:Fire(self.currentSpeed)
	end
end



function MovementController.SetupCharacter(self: Controller, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.AutoRotate = false
	local animator = humanoid:WaitForChild("Animator") :: Animator	
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local mainAttach = Instance.new("Attachment", root)
	local velocity = Instance.new("LinearVelocity", root)
	velocity.Attachment0 = mainAttach
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.Enabled = self.movementEnabled
	velocity.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	velocity.MaxAxesForce = Vector3.new(MovementController.Config.MaxForce, 0, MovementController.Config.MaxForce)
	
	local oriAttach = Instance.new("Attachment", game.Workspace.Terrain)
	oriAttach.Name = "PlayerOrientationAttachment"
	local orientation = Instance.new("AlignOrientation", root)
	orientation.Attachment0 = mainAttach
	orientation.Attachment1 = oriAttach
	orientation.RigidityEnabled = true
	
	character:SetAttribute("Sprinting", self.sprinting:Get())
	character:SetAttribute("Crouching", self.crouching:Get())
	humanoid:SetAttribute("MovementSpeed", self.currentSpeed)
	
	self._char = character
	self._humanoid = humanoid
	self._root = root
	self._mainAttach = mainAttach
	self._velocity = velocity
	self._alignOrientation = orientation
	self._orientationAttach = oriAttach
	task.spawn(function()
		local animsT = {}
		for _, anim in MovementAnims:GetChildren() do
			animsT[anim.Name] = animator:LoadAnimation(anim)
			animsT[anim.Name]:Play()
		end
		self._anims = animsT :: anims
	end)
	task.spawn(function()
		local attach = root:WaitForChild("FootstepAttachment") :: Attachment
		repeat task.wait() until Speaker.InstanceSpeakers[attach]
		for _, s in Speaker.InstanceSpeakers[attach] do
			if (s :: Speaker.Class):GetName() == "ServerFootsteps" then
				(s :: Speaker.Class):ClientMute()
			end
		end
		if self._char == character then
			self.speaker = Speaker.new(attach, "ClientFootsteps")
		end
	end)
end


function MovementController.RemoveCharacter(self: Controller, character: Model)
	if self._char ~= character then
		return
	end
	
	self._char = nil
	self._humanoid = nil
	self._root = nil
	self._velocity = nil
	self._mainAttach = nil
	self._anims = nil
	if self._orientationAttach then
		self._orientationAttach:Destroy()
		self._orientationAttach = nil
	end
	self._alignOrientation = nil
	self.crouching:Set(false)
	self.sprinting:Set(false)
end


return MovementController