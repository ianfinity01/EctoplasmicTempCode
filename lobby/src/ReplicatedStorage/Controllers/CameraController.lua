--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local Camera = require(ReplicatedStorage.Classes.Core.Camera)
local PrimaryCamera = require(ReplicatedStorage.Classes.Cameras.PrimaryCamera)
local CameraOffsetter = require(ReplicatedStorage.Classes.Core.CameraOffsetter)
local TiltOffsetter = require(ReplicatedStorage.Classes.CameraOffsetters.TiltOffsetter)
local WalkBobble = require(ReplicatedStorage.Classes.CameraOffsetters.WalkBobble)
local CameraShake = require(ReplicatedStorage.Classes.CameraOffsetters.CameraShake)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ModifierManager = require(ReplicatedStorage.Classes.Util.ModifierManager)

-- CONSTANTS
local player = Players.LocalPlayer

-- CONTROLLERS
local ViewmodelController = require(ReplicatedStorage.Controllers.ViewmodelController)

-- INITIALIZATION


-- CONTROLLER DEF
local CameraController = {
	Name = "CameraController",
	_destroyConn = nil :: EventEmitter.Connection?,
	GlobalOffsetters = {},
	FrameIndex = 0,
	CurrentCamera = nil :: Camera.Class?,
	CurrentCameraChanged = EventEmitter.new(),
	CursorSettingsChanged = EventEmitter.new(),
	_cursorChangeConn = nil :: EventEmitter.Connection?,
	_characterConns = {} :: {RBXScriptConnection},
	FOV = ModifierManager.new(70),
	CameraUncontrollability = ModifierManager.new(0)
}

-- TYPE DEF
export type Controller = typeof(CameraController) & {
	MainCamera: PrimaryCamera.Class,
	MainCameraBobble: WalkBobble.Class
}

function CameraController.KnitStart(self: Controller)
	player.CameraMinZoomDistance = 0.5
	player.CameraMaxZoomDistance = 0.5
	
	Camera.NewCamera:Connect(function(camera: Camera.Class)
		camera._globalOffsetters = self.GlobalOffsetters
	end)
	
	self.MainCamera = PrimaryCamera.new()
	self.MainCamera:AddOffsetter(TiltOffsetter.new())
	self.MainCameraBobble = WalkBobble.new()
	self.MainCamera:AddOffsetter(self.MainCameraBobble)
	self.MainCamera:AddOffsetter(CameraShake.new(0.1, 0.5, 0, 0.25))
	self:SetCamera(self.MainCamera)
	
	RunService.RenderStepped:Connect(function(deltaTime)
		self:OnFrame(deltaTime)
		
		local char = player.Character
		if char then
			self:UpdateCharacterTransparency(char)
		end
	end)
	
	if player.Character then
		self:HandleCharacter(player.Character)
	end
	
	player.CharacterAdded:Connect(function(char)
		self:HandleCharacter(char)
	end)
	player.CharacterRemoving:Connect(function(char)
		for _, cam in Camera.Cameras do
			(cam :: Camera.Class):CharacterDied()
		end
	end)
end

function CameraController.UpdateCharacterTransparency(self: Controller, character: Model)
	local transp = self:GetBodyPartTransparency()
	for _, part in pairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = transp
		elseif part:IsA("ParticleEmitter") then
			--local original: NumberSequence = part:GetAttribute("OriginalTransparency") or part.Transparency
			--part:SetAttribute("OriginalTransparency", original)
			--local points = {}
			
			--for i, point in original.Keypoints do
			--	points[i] = NumberSequenceKeypoint.new(point.Time, 1 - (1 - point.Value)*(1 - transp), point.Envelope)
			--end
			
			--local new = NumberSequence.new(points)
			--part.Transparency = new
			part.LocalTransparencyModifier = 1
		elseif part:IsA("SurfaceGui") then
			local original: number = part:GetAttribute("OriginalMaxDistance") or part.MaxDistance
			part:SetAttribute("OriginalMaxDistance", original)
			
			if transp == 1 then
				part.MaxDistance = 0.001
			else
				part.MaxDistance = original
			end
		elseif part:IsA("Texture") then
			part.LocalTransparencyModifier = transp
		end
	end
end

function CameraController.GetBodyPartTransparency(self: Controller): number
	local cam = (self.CurrentCamera or self.MainCamera) :: Camera.Class
	return cam.HideCharacter and 1 or 0
end

function CameraController.HandleCharacter(self: Controller, character: Model)
	for i = #self._characterConns, 1, -1 do
		local conn = self._characterConns[i]
		conn:Disconnect()
		table.remove(self._characterConns, i)
	end
	
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	table.insert(self._characterConns, humanoid.Died:Once(function()
		for _, cam in Camera.Cameras do
			(cam :: Camera.Class):CharacterDied()
		end
	end))
	self:UpdateCharacterTransparency(character)
end

function CameraController.OnFrame(self: Controller, deltaTime)
	self.FrameIndex += 1
	game.Workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
	UserInputService.MouseBehavior = (self.CurrentCamera or self.MainCamera).LockMouse and Enum.MouseBehavior.LockCenter or Enum.MouseBehavior.Default
	for _, camera: Camera.Class in pairs(Camera.Cameras) do
		task.spawn(function()
			camera:OnFrame(deltaTime, self.FrameIndex, self.CameraUncontrollability:GetValue())

			if camera == (self.CurrentCamera or self.MainCamera) then
				camera:ActiveFrame(deltaTime, self.FrameIndex, self.CameraUncontrollability:GetValue())
			else
				camera:InactiveFrame(deltaTime, self.FrameIndex, self.CameraUncontrollability:GetValue())
			end
		end)
	end
	local cam = (self.CurrentCamera or self.MainCamera)
	local offsettedCF = cam:_applyOffsets(cam.cam.CFrame, deltaTime, self.FrameIndex)
	game.Workspace.CurrentCamera.CFrame = ViewmodelController:Update(cam, offsettedCF, deltaTime)
	self.FOV:SetBase(cam.cam.FieldOfView)
	game.Workspace.CurrentCamera.FieldOfView = self.FOV:GetValue()
end

function CameraController.SetCamera(self: Controller, camera: Camera.Class)
	if camera.destroyed then
		error("Attempt to set destroyed camera as current camera")
	end
	
	if self._destroyConn then
		self._destroyConn:Disconnect()
		self._destroyConn = nil
	end
	
	if self._cursorChangeConn then
		self._cursorChangeConn:Disconnect()
		self._cursorChangeConn = nil
	end
	
	self.CurrentCamera = camera
	
	self._destroyConn = camera.onDestroy:Once(function()
		self:SetCamera(self.MainCamera)
	end)
	self._cursorChangeConn = camera.cursorSettingsChanged:Connect(function()
		self.CursorSettingsChanged:Emit()
	end)
	
	self.CurrentCameraChanged:Emit(camera)
	self.CursorSettingsChanged:Emit()
end

function CameraController.AddGlobalOffsetter(self: Controller, offsetter: CameraOffsetter.Class)
	if table.find(self.GlobalOffsetters, offsetter) then
		return
	end
	
	local added = false
	for ind, other in pairs(self.GlobalOffsetters) do
		if other.Priority > offsetter.Priority then
			table.insert(self.GlobalOffsetters, ind, offsetter)
			added = true
			break
		end
	end
	if not added then
		table.insert(self.GlobalOffsetters, offsetter)
	end
end

function CameraController.RemoveGlobalOffsetter(self: Controller, offsetter: CameraOffsetter.Class): boolean
	local ind = table.find(self.GlobalOffsetters, offsetter)
	
	if not ind then
		return false
	end
	
	table.remove(self.GlobalOffsetters, ind)
	return true
end

function CameraController.ClearGlobalOffsetters(self: Controller, offsetter: CameraOffsetter.Class): {CameraOffsetter.Class}
	local copy = table.clone(self.GlobalOffsetters)
	
	table.clear(self.GlobalOffsetters)
	
	return copy
end

return CameraController :: Controller