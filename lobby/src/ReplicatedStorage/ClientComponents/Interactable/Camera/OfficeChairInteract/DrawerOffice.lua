--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CONTROLLERS
local InteractionController = require(ReplicatedStorage.Controllers.InteractionController)
local InteractionTextController = require(ReplicatedStorage.Controllers.InteractionTextController)
local KeyBindController = require(ReplicatedStorage.Controllers.KeyBindController)

local DrawerOffice = {}
DrawerOffice.__index = DrawerOffice
DrawerOffice.Tag = "DrawerOffice"
DrawerOffice.Config = {
	HoverTransparency = 0,
	RegularTransparency = 0.75
}

local ParentComponent = require(ReplicatedStorage.ClientComponents.Interactable.Camera.OfficeChairInteract)
setmetatable(DrawerOffice, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	drawer: Drawer,
	_interactText: InteractionTextController.Text?
}, DrawerOffice)) & ParentComponent.Class
export type Component = typeof(DrawerOffice) & ParentComponent.Component
type Drawer = Model & {
	Highlight: Highlight,
	Drawer: MeshPart,
	DrawerEnd: MeshPart,
	DrawerHandle: MeshPart,
	PlaqueFrame: MeshPart,
	Interact: BasePart,
	Plaque: BasePart & {
		SurfaceGui: SurfaceGui & {
			TextLabel: TextLabel
		}
	}
}

function DrawerOffice.new(instance: Instance) : Class
	local self = setmetatable({}, DrawerOffice) :: Class
	self:_init(instance)

	return self
end

function DrawerOffice._init(self: Class, instance: Instance)
	self.drawer = instance.Parent :: Drawer
	ParentComponent._init(self, instance)
end

function DrawerOffice.OnHover(self: Class)
	if not self._interactText then
		local key = KeyBindController:GetKeybind(Enums.KeyBind.Interact)
		self._interactText = InteractionTextController:AddInteraction(key, "Open Drawer", Enums.InteractionTextPriority.Interaction)
	end
	
	self.drawer.Highlight.OutlineTransparency = DrawerOffice.Config.HoverTransparency
	ParentComponent.OnHover(self)
end

function DrawerOffice.Unhover(self: Class)
	if self._interactText then
		self._interactText:Remove()
		self._interactText = nil
	end
	
	self.drawer.Highlight.OutlineTransparency = DrawerOffice.Config.RegularTransparency
	ParentComponent.Unhover(self)
end

function DrawerOffice.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

function DrawerOffice.OnEnable(self: Class)
	self.drawer.Highlight.Enabled = true
	ParentComponent.OnEnable(self)
end

function DrawerOffice.OnDisable(self: Class)	
	self.drawer.Highlight.Enabled = false
	ParentComponent.OnDisable(self)
end

return DrawerOffice :: Component