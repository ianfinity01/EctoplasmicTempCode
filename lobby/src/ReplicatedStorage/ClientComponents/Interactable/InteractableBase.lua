--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InteractableBase = {}
InteractableBase.__index = InteractableBase
InteractableBase.Interactable = true

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(InteractableBase, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	instance: BasePart | Model
}, InteractableBase)) & ParentComponent.Class
export type Component = typeof(InteractableBase) & ParentComponent.Component

function InteractableBase.new(instance: Instance) : Class
	local self = setmetatable({}, InteractableBase) :: Class
	self:_init(instance)

	return self
end

function InteractableBase._init(self: Class, instance: Instance)
	if not instance:IsA("BasePart") and not instance:IsA("Model") then
		error(`{script.Name} components must be put on a BasePart or Model`)
	end
	
	ParentComponent._init(self, instance)
	
end

function InteractableBase.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

function InteractableBase.GetText(self: Class): string?
	return nil
end

function InteractableBase.Interact(self: Class, castRes: RaycastResult)

end

function InteractableBase.DisabledInteract(self: Class, castRes: RaycastResult)
	
end

function InteractableBase.InteractEnd(self: Class)
	
end

function InteractableBase.DisabledInteractEnd(self: Class)
	
end

return InteractableBase :: Component