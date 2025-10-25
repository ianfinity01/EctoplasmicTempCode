--!strict
local ImageScaleHover = {}
ImageScaleHover.__index = ImageScaleHover

local lerpSpeed = 6
local zoomAmount = 0.125

local ImageSize = Vector2.new(900,900)

local ParentComponent = require(script.Parent.HoverBase)
setmetatable(ImageScaleHover, ParentComponent)

-- TYPEDEF
export type Class = typeof(setmetatable({}::{
	image: ImageLabel,
	baseRectSize: Vector2,
	baseRectOffset: Vector2,
	animPos: number,
	lastAnimPos: number,
}, ImageScaleHover)) & ParentComponent.Class
export type Component = typeof(ImageScaleHover) & ParentComponent.Component

function ImageScaleHover.new(instance: Instance): Class
	local self = setmetatable({}, ImageScaleHover) :: Class
	self:_init(instance)
	
	return self
end

function ImageScaleHover._init(self: Class, instance: Instance)
	ParentComponent._init(self, instance)
	
	local parent = self.instance.Parent	:: Instance
	if not parent then
		error(`{tostring(script.Name)} must be on objects with a non-nil parent`)
	end
	
	local img = parent:FindFirstChild("Image")
	
	if not img or not img:IsA("ImageLabel") then
		error(`{tostring(self.Tag)} must be on objects that are parented to something with an ImageLabel "Image" inside it`)
	end
	
	self.image = img
	self.baseRectSize = self.image.ImageRectSize
	if self.baseRectSize == Vector2.zero then
		self.baseRectSize = ImageSize
	end
	self.baseRectOffset = self.image.ImageRectOffset
	self.animPos = 0
end

function ImageScaleHover.UpdateAnimation(self: Class)
	self.image.ImageRectSize = self.baseRectSize * (1 - self.animPos * zoomAmount)
	local delta = self.image.ImageRectSize - self.baseRectSize
	self.image.ImageRectOffset = self.baseRectOffset - delta/2
end

function ImageScaleHover.OnFrame(self: Class, dt: number)
	local targetPos = 0
	if self.mouseDown then
		targetPos = 0
	elseif self.hovering then
		targetPos = 1
	end
	
	local delta = targetPos - self.animPos
	if delta < 0.001 and delta > -0.001 then
		return
	end
	
	local alpha = 1 - 0.5^(dt * lerpSpeed)
	self.lastAnimPos = self.animPos
	self.animPos = (targetPos - self.animPos) * alpha + self.animPos
	
	self:UpdateAnimation()
end

function ImageScaleHover.Destroy(self: Class)
	ParentComponent.Destroy(self)
end

return ImageScaleHover :: Component