--!strict
local SlideIn = {}
SlideIn.__index = SlideIn

local ParentComponent = require(script.Parent.SlideInBase)
setmetatable(SlideIn, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	block: TextButton
}, SlideIn)) & ParentComponent.Class
export type Component = typeof(SlideIn) & ParentComponent.Component

type Gui = (GuiBase | Folder) & {Block: TextButton, Block2: TextButton, Block3: TextButton}

function SlideIn.new(instance: Instance) : Class
	local self = setmetatable({}, SlideIn) :: Class
	self:_init(instance)

	return self
end

function SlideIn._init(self: Class, instance: Instance)
	local gui = (instance:FindFirstAncestorWhichIsA("Folder") or instance:FindFirstAncestorWhichIsA("GuiBase")) :: Gui
	if not gui then
		error("SlideIn object must be an ancestor of a Gui")
	end
	
	ParentComponent._init(self, instance)
	
	if instance.Name == "Popup" then
		self.block = gui.Block3
	elseif instance.Name == "Difficulties" or instance.Name == "Warning" then
		self.block = gui.Block2
	else
		self.block = gui.Block
	end
end

function SlideIn.SetVisibleInstant(self: Class, visible)
	self.block.Visible = visible
	ParentComponent.SetVisibleInstant(self, visible)
end

function SlideIn.SetVisible(self: Class, visible)
	self.block.Visible = visible
	ParentComponent.SetVisible(self, visible)
end

function SlideIn.Destroy(self: Class)
	if self.Visible then
		self.block.Visible = false
	end
	
	ParentComponent.Destroy(self)
end

return SlideIn :: Component