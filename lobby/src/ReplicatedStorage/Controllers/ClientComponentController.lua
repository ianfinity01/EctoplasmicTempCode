--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local ComponentBase = require(ReplicatedStorage.Classes.Core.ComponentBase)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONSTANTS
local ComponentFolder = ReplicatedStorage.ClientComponents
local SharedComponentFolder = ReplicatedStorage.SharedComponents

-- CONTROLLER DEF
local ClientComponentController = {
	Name = "ClientComponentController",
	UnrequiredComponents = {} :: {[string]: ModuleScript},
	Components = {} :: {[string]: Component},
	ComponentTags = {} :: {[Component]: string},
	InstanceComponents = {} :: {[Instance]: {[Component]: ComponentBase.Class}},
	PreparingComponents = {} :: {[Instance]: {[Component]: true}},
	ComponentPrepared = EventEmitter.new() :: EventEmitter.Class<>
}

-- TYPE DEF
export type Controller = typeof(ClientComponentController)
export type Component = ComponentBase.Component

function ClientComponentController.GetInstanceComponentByTag(self: Controller, object: Instance, tag: string): ComponentBase.Class?
	local Component = self.Components[tag]
	if self.UnrequiredComponents[tag] and not Component then
		local NewComponent = require(self.UnrequiredComponents[tag]) :: Component
		self.UnrequiredComponents[tag] = nil
		self.Components[tag] = NewComponent
		self.ComponentTags[NewComponent] = tag
		Component = NewComponent
	end
	if not Component then
		error("Tag is not associated with a Component.")
	end

	while (self.PreparingComponents[object] and self.PreparingComponents[object][Component]) do
		self.ComponentPrepared:Wait()
	end

	local ret = nil
	local objComps = self.InstanceComponents[object]
	if objComps then
		ret = objComps[Component]
	end

	if not ret and object:HasTag(tag) then
		return self:_addComponentToInstance(tag, object)
	end

	return ret
end

function ClientComponentController._addComponentToInstance(self: Controller, tag: string, object: Instance)
	local Component = self.Components[tag]
	if self.UnrequiredComponents[tag] and not Component then
		local NewComponent = require(self.UnrequiredComponents[tag]) :: Component
		self.UnrequiredComponents[tag] = nil
		self.Components[tag] = NewComponent
		self.ComponentTags[NewComponent] = tag
		Component = NewComponent
	end
	if not Component then
		error("Tag is not associated with a Component.")
	end

	while (self.PreparingComponents[object] and self.PreparingComponents[object][Component]) do
		self.ComponentPrepared:Wait()
	end

	if self.InstanceComponents[object] and self.InstanceComponents[object][Component] then
		return self.InstanceComponents[object][Component]
	end

	if not self.PreparingComponents[object] then
		self.PreparingComponents[object] = {}
	end

	self.PreparingComponents[object][Component] = true

	local component
	local s, e = pcall(function()
		component = Component.new(object)
	end)

	if not s then
		self.PreparingComponents[object][Component] = nil
		self.ComponentPrepared:Fire()
		error(`Failed to create component on object:\n`..e)
	end

	if not self.InstanceComponents[object] then
		self.InstanceComponents[object] = {}
	end
	self.InstanceComponents[object][Component] = component

	self.PreparingComponents[object][Component] = nil
	self.ComponentPrepared:Fire()

	return component
end

function ClientComponentController._removeComponentFromInstance(self: Controller, tag: string, object: Instance)
	local Component = self.Components[tag]
	if not Component then
		return
	end

	while (self.PreparingComponents[object] and self.PreparingComponents[object][Component]) do
		self.ComponentPrepared:Wait()
	end

	local objComps = self.InstanceComponents[object]
	if not objComps then
		return
	end
	local component = objComps[Component]
	if not component then
		return
	end
	objComps[Component] = nil

	local empty = true
	for Comp, comp in objComps do
		empty = false
		break
	end

	if empty then
		self.InstanceComponents[object] = nil
	end
	component:Destroy()
end

function ClientComponentController.GetComponentsOnObject(self: Controller, object: Instance): {ComponentBase.Class}
	local dictionary = self.InstanceComponents[object] or {}
	local list = {}
	for _, val in dictionary :: {[ComponentBase.Component]: ComponentBase.Class} do
		table.insert(list, val)
	end
	return list
end

function ClientComponentController.IsComponentWhichExtendsPreparing(self: Controller, object: Instance, TargetComponent: Component): boolean
	if not self.PreparingComponents[object] then
		return false
	end
	
	for Component, _ in self.PreparingComponents[object] do
		local meta = Component
		while meta do
			if meta == TargetComponent :: any then
				return true
			end

			meta = getmetatable(meta)
		end
	end
	return false
end

function ClientComponentController.GetComponentOnObjectWhichIsA(self: Controller, object: Instance, Component: Component): ComponentBase.Class?	
	while self:IsComponentWhichExtendsPreparing(object, Component) do
		self.ComponentPrepared:Wait()
	end
	
	for _, component in (self.InstanceComponents[object] or {}) :: {[Component]: ComponentBase.Class} do
		if component:IsA(Component) then
			return component
		end
	end
	
	return nil
end

function ClientComponentController.KnitStart(self: Controller)
	for tag, UnrequiredComponent in self.UnrequiredComponents do
		for _, object in CollectionService:GetTagged(tag) do
			task.spawn(function()
				self:_addComponentToInstance(tag, object)
			end)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(object: Instance)
			self:_addComponentToInstance(tag, object)
		end)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(object: Instance)
			self:_removeComponentFromInstance(tag, object)
		end)
	end

	local ComponentService = Knit.GetService("ComponentService")
	ComponentService.ServerMessage:Connect(function(instance: Instance, tag: string, ...)
		local component = self:GetInstanceComponentByTag(instance, tag)

		if not component then
			return
		end

		component:ServerSignal(...)
	end)
end

function ClientComponentController.BeforeLoaded(self: Controller)
	for _, componentModule in ComponentFolder:GetDescendants() do
		if not componentModule:IsA("ModuleScript") then
			continue
		end

		self.UnrequiredComponents[componentModule.Name] = componentModule
	end
	
	for _, componentModule in SharedComponentFolder:GetDescendants() do
		if not componentModule:IsA("ModuleScript") then
			continue
		end

		self.UnrequiredComponents[componentModule.Name] = componentModule
	end
end

return ClientComponentController