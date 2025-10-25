--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local TableEquals = require(ReplicatedStorage.Modules.TableEquals)
local Enums = require(ReplicatedStorage.Enums)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Item = require(ReplicatedStorage.Classes.Core.Item)
local TieredItem = require(ReplicatedStorage.Classes.Items.Base.TieredItem)

-- COMPONENTS
local InteractableBase = require(ReplicatedStorage.ClientComponents.Interactable.InteractableBase)

-- CONTROLLERS
local CameraController = require(ReplicatedStorage.Controllers.CameraController)
local ComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)
local InteractionTextController = require(ReplicatedStorage.Controllers.InteractionTextController)
local KeyBindController = require(ReplicatedStorage.Controllers.KeyBindController)

-- CONSTANTS
local player = Players.LocalPlayer
local mouse = player:GetMouse()

-- INITIALIZATION


-- CONTROLLER DEF
local InteractionController = {
	Name = "InteractionController",
	Config = {
		InteractionDistance = 5
	},
	HoverTarget = nil :: BasePart?,
	HoverInteractables = nil :: {InteractableBase.Class}?,
	RaycResult = nil :: RaycastResult?,
	RaycParams = RaycastParams.new(),
	Disables = setmetatable({}, {__mode = "k"}) :: {Disabler},
	InteractablesChanged = EventEmitter.new() :: EventEmitter.Class<{InteractableBase.Class}>,
	HoverTargetChanged = EventEmitter.new() :: EventEmitter.Class<BasePart>,
	DisabledChanged = EventEmitter.new() :: EventEmitter.Class<>,
	CurrentInteracting = nil :: InteractableBase.Class?,
	CurrentInteractingDisabled = false
}

-- CLASS DEF
local DisablerMeta = {}
DisablerMeta.__index = DisablerMeta

-- TYPE DEF
export type Controller = typeof(InteractionController) & {
	InteractionText: InteractionTextController.Text
}
export type Disabler = typeof(setmetatable({}::{}, DisablerMeta))

function InteractionController.KnitStart(self: Controller)
	local key = KeyBindController:GetKeybind(Enums.KeyBind.Interact)
	self.InteractionText = InteractionTextController:AddInteraction(key, "Interact", Enums.InteractionTextPriority.Interaction)
	self.InteractionText:SetEnabled(false)
	
	self.RaycParams.CollisionGroup = "Interact"
	self.RaycParams.IgnoreWater = true
	self.RaycParams.FilterType = Enum.RaycastFilterType.Exclude
	
	RunService.RenderStepped:Connect(function(deltaTime)
		if not CameraController.CurrentCamera then
			return
		end
		
		self.RaycParams.FilterDescendantsInstances = {player.Character}
		local currentCamera = game.Workspace.CurrentCamera
		local res = game.Workspace:Raycast(
			currentCamera.CFrame.Position,
			currentCamera.CFrame.LookVector * self.Config.InteractionDistance,
			self.RaycParams
		)
		
		local newHoverInteractables = nil
		local newHoverTarget = nil
		if res and res.Instance and res.Instance:IsA("BasePart") then
			newHoverTarget = res.Instance
			self.RaycResult = res
			
			local components = {}
			for _, component in ComponentController:GetComponentsOnObject(res.Instance) do
				if component.Interactable then
					table.insert(components, component)
				end
			end
			
			local model = res.Instance:FindFirstAncestorWhichIsA("Model")
			if model then
				for _, component in ComponentController:GetComponentsOnObject(model) do
					if component.Interactable then
						table.insert(components, component)
					end
				end
			end
			
			if #components ~= 0 then
				newHoverInteractables = components :: {InteractableBase.Class}
			end
		else
			self.RaycResult = nil
		end
		
		if self.HoverTarget ~= newHoverTarget then
			self.HoverTarget = newHoverTarget
			self.HoverTargetChanged:Fire(newHoverTarget)
		end
		
		if not TableEquals(self.HoverInteractables, newHoverInteractables) then
			self.HoverInteractables = newHoverInteractables
			self.InteractablesChanged:Fire(newHoverInteractables)
		end
		
		self:_updateInteractionText()
	end)
	
	mouse.Button1Down:Connect(function()
		if not self:CanInteract(true) then
			return
		end
		
		if not self.HoverInteractables or not self.RaycResult then
			return
		end
		
		for _, interactable in self.HoverInteractables do
			local disabled = self:IsDisabled()
			self.CurrentInteractingDisabled = disabled
			self.CurrentInteracting = interactable
			if disabled then
				interactable:DisabledInteract(self.RaycResult)
			else
				interactable:Interact(self.RaycResult)
			end
		end
	end)
	
	UserInputService.InputEnded:Connect(function(obj)
		if obj.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local interacting = self.CurrentInteracting
		if interacting then
			self.CurrentInteracting = nil
			if self.CurrentInteractingDisabled then
				interacting:DisabledInteractEnd()
			else
				interacting:InteractEnd()
			end
		end
	end)
	
	self.InteractablesChanged:Connect(function(interactables)
	end)
	
	self.DisabledChanged:Connect(function()
		if self:IsDisabled() then
			local interacting = self.CurrentInteracting
			if interacting and not self.CurrentInteractingDisabled then
				self.CurrentInteracting = nil
				interacting:InteractEnd()
			end
		end
	end)
end

function InteractionController._updateInteractionText(self: Controller)
	self.InteractionText:SetEnabled((not self:IsDisabled()) and (self.HoverInteractables and #self.HoverInteractables ~= 0 or false))
	
	local interactText = nil :: string?
	if self.HoverInteractables then
		for _, interactable in self.HoverInteractables do
			interactText = interactable:GetText()
			break
		end
	end
	
	self.InteractionText:SetText(interactText or "Interact")
end

function InteractionController.CanInteract(self: Controller, ignoreDisabled: boolean?): boolean
	return (ignoreDisabled or not self:IsDisabled()) and player.Character and player.Character:FindFirstChild("Humanoid") and player.Character.Humanoid.Health > 0
end

function InteractionController.IsDisabled(self: Controller): boolean
	return #self.Disables ~= 0
end

function InteractionController.CreateDisable(self: Controller)
	local disabler = setmetatable({}, DisablerMeta)
	
	local lastDisabled = self:IsDisabled()
	table.insert(self.Disables, disabler)
	
	if not lastDisabled then
		self.DisabledChanged:Fire(true)
	end
	
	return disabler
end

function DisablerMeta.Remove(self: Disabler)
	local ind = table.find(InteractionController.Disables, self)
	if not ind then
		return
	end
	table.remove(InteractionController.Disables, ind)
	if not (InteractionController :: Controller):IsDisabled() then
		InteractionController.DisabledChanged:Fire(false)
	end
end

return InteractionController :: Controller