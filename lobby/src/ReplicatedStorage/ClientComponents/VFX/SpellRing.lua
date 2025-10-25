--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- MODULES
local GetNumberSequenceValue = require(ReplicatedStorage.Modules.GetNumberSequenceValue)

-- CLASSES
local Sequence = require(ReplicatedStorage.Classes.Util.Sequence)

local SpellRing = {}
SpellRing.__index = SpellRing
SpellRing.Config = {
	Speed = 300,
	Brightness = 4,
	IntroScales = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0) ,
		NumberSequenceKeypoint.new(0.6, 1.1),
		NumberSequenceKeypoint.new(1, 1)
	}),
	IntroBrightnesses = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0) ,
		NumberSequenceKeypoint.new(0.6, 15),
		NumberSequenceKeypoint.new(1, 4)
	}),
	IntroOpacity = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0) ,
		NumberSequenceKeypoint.new(0.6, 1),
		NumberSequenceKeypoint.new(1, 1)
	})
}

local ParentComponent = require(ReplicatedStorage.Classes.Core.ComponentBase)
setmetatable(SpellRing, ParentComponent)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_frameConn: RBXScriptConnection,
	_seed: number,
	_inner: BasePart,
	_outer: BasePart,
	_handle: BasePart,
	_surfaceGuis: {SurfaceGui},
	_images: {[ImageLabel]: number},
	_particles: {ParticleEmitter},
	_introSequence: Sequence.Class?,
	_descendantConn: RBXScriptConnection,
	_currOpacity: number,
	_spinOpacity: number,
	_startT: number
}, SpellRing)) & ParentComponent.Class
export type Component = typeof(SpellRing) & ParentComponent.Component

function SpellRing.new(instance: Instance) : Class
	local self = setmetatable({}, SpellRing) :: Class
	self:_init(instance)

	return self
end

function SpellRing._init(self: Class, instance: Instance)
	for _, child in instance:GetChildren() do
		if not child:IsA("BasePart") then
			continue
		end
		
		if child.Name:sub(1, ("Inner"):len()) == "Inner" then
			self._inner = child
		end
		if child.Name:sub(1, ("Outer"):len()) == "Outer" then
			self._outer = child
		end
		if child.Name:sub(1, ("Handle"):len()) == "Handle" then
			self._handle = child
		end
	end
	
	if not self._inner or not self._outer or not self._handle then
		error("No inner, handle, or outer on spell ring")
	end
	
	ParentComponent._init(self, instance)
	
	self._currOpacity = 1
	self._spinOpacity = 1
	self._startT = tick()
	
	self._surfaceGuis = {}
	self._images = {}
	for _, gui in self._inner:GetChildren() do
		if gui:IsA("SurfaceGui") then
			table.insert(self._surfaceGuis, gui)
		end
	end
	for _, gui in self._outer:GetChildren() do
		if gui:IsA("SurfaceGui") then
			table.insert(self._surfaceGuis, gui)
		end
	end
	for _, img in self._inner:GetDescendants() do
		if img:IsA("ImageLabel") then
			self._images[img] = 1
		end
	end
	for _, img in self._outer:GetDescendants() do
		if img:IsA("ImageLabel") then
			self._images[img] = -1
		end
	end
	
	self._particles = {}
	for _, particle in self._handle:GetDescendants() do
		if particle:IsA("ParticleEmitter") then
			table.insert(self._particles, particle)
		end
	end
	
	--self._descendantConn = instance.DescendantAdded:Connect(function()

	--end)
	
	self._seed = math.random(-200, 200)
	
	self._frameConn = RunService.RenderStepped:Connect(function(dt)
		self:OnFrame(dt)
	end)
	
	self:_brightness(self.Config.Brightness)
	self:_opacity(1)
end

function SpellRing.DoIntro(self: Class, length: number)
	if self._introSequence then
		self._introSequence:Cancel()
	end
	local seq = Sequence.new({
		{
			Exec = function()
				self:_opacity(0)
				
				local start = tick()
				while tick() < start + length do
					local t = (tick() - start)/length
					self:_scale(GetNumberSequenceValue(self.Config.IntroScales, t) :: number)
					self:_brightness(GetNumberSequenceValue(self.Config.IntroBrightnesses, t) :: number)
					self:_opacity(GetNumberSequenceValue(self.Config.IntroOpacity, t) :: number)
					RunService.RenderStepped:Wait()
				end
				
				self:_scale(1)
				self:_brightness(self.Config.Brightness)
				self:_opacity(1)
			end,
			Cancel = function()
				self:_opacity(0)
				self:_scale(1)
				self:_brightness(self.Config.Brightness)
			end
		},
	}, function()
		self._introSequence = nil
	end)
	seq:Run()
	self._introSequence = seq
end

function SpellRing.Hide(self: Class)
	if self._introSequence then
		self._introSequence:Cancel()
	end
	
	self:_opacity(0)
	self:_scale(1)
	self:_brightness(self.Config.Brightness)
end

function SpellRing.Show(self: Class)
	if self._introSequence then
		self._introSequence:Cancel()
	end
	
	self:_opacity(1)
	self:_scale(1)
	self:_brightness(self.Config.Brightness)
end

function SpellRing.SetScale(self: Class, scale: number)
	self:_scale(scale)
end

function SpellRing.SetOpacity(self: Class, opacity: number)
	self:_opacity(opacity)
end

function SpellRing.SetTransparency(self: Class, transparency: number)
	self:SetOpacity(1 - transparency)
end

function SpellRing.CalculateScaleFromControl(self: Class, ctrl: Vector3)
	local dist = (self._handle.Position - ctrl).Magnitude
	return dist / math.min(self._handle.Size.Y, self._handle.Size.Z) * 2
end

function SpellRing.OnFrame(self: Class, dt: number)
	local t = tick() - self._startT
	local rotationNoise = math.noise(t*5, self._seed) + 0.5
	local rotationMultip = (1-rotationNoise^3)

	local opacityNoise = math.noise(t*4, self._seed + 100) + 0.5
	local opacityMultip = (1-opacityNoise^3)
	self._spinOpacity = opacityMultip

	self:_rot(self.Config.Speed * dt*rotationMultip)
	self:_opacity(self._currOpacity)
end

function SpellRing._rot(self: Class, amt)
	for img, multip in self._images do
		img.Rotation += multip * amt
	end
end

function SpellRing._opacity(self: Class, opacity)
	self._currOpacity = opacity
	opacity *= self._spinOpacity
	for img, multip in self._images do
		img.ImageTransparency = 1 - opacity
	end
	
	for _, particle in self._particles do
		particle.Enabled = opacity > 0
	end
end

function SpellRing._scale(self: Class, scale: number)
	for img, _ in self._images do
		img.Size = UDim2.new(scale, 0, scale, 0)
	end
end

function SpellRing._brightness(self: Class, brightness: number)
	for _, gui in self._surfaceGuis do
		gui.Brightness = brightness
	end
end

function SpellRing.Destroy(self: Class)
	self._frameConn:Disconnect()
	
	ParentComponent.Destroy(self)
end

return SpellRing :: Component