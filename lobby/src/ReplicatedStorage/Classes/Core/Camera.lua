--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Offsetter = require(ReplicatedStorage.Classes.Core.CameraOffsetter)
local ParentClass = require(ReplicatedStorage.BaseClass)
local Flickerer = require(ReplicatedStorage.Classes.Util.Flickerer)

local Camera = {}
Camera.__index = Camera
Camera.Cameras = setmetatable({}, {__mode = "k"}) :: {Class}
Camera.NewCamera = EventEmitter.new()
Camera.LockMouse = true
Camera.HideCursor = false
Camera.HideCharacter = true
Camera.IncludeViewmodel = false
setmetatable(Camera, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	cam: Camera,
	destroyed: boolean,
	onDestroy: EventEmitter.Class<>,
	hideSelf: boolean,
	offsetters: {Offsetter.Class},
	_globalOffsetters: {Offsetter.Class},
	cursorSettingsChanged: EventEmitter.Class<>
}, Camera)) & ParentClass.Class

function Camera.new(camera: Camera?): Class
	error(`Attempt to create object of abstract class {script.Name}.`)
end

function Camera._init(self: Class, camera: Camera?)
	ParentClass._init(self)
	
	self.offsetters = {}
	self._globalOffsetters = {}
	self.destroyed = false
	self.hideSelf = false
	self.cam = camera or Instance.new("Camera")
	self.onDestroy = EventEmitter.new()
	self.cursorSettingsChanged = EventEmitter.new()
	
	table.insert(Camera.Cameras, self)
	Camera.NewCamera:Fire(self)
end

function Camera._applyOffsets(self: Class, cf: CFrame, deltaTime: number, frameIndex: number): CFrame
	for _, offset in self.offsetters do
		local s, e = pcall(function()
			cf = offset:Transform(self, cf, deltaTime, frameIndex)
		end)
		if not s then
			warn(`Error while applying camera offsets:\n{e}`)
		end
	end

	for _, offset in self._globalOffsetters do
		local s, e = pcall(function()
			cf = offset:Transform(self, cf, deltaTime, frameIndex)
		end)
		if not s then
			warn(`Error while applying camera offsets:\n{e}`)
		end
	end

	return cf
end

function Camera.AddOffsetter(self: Class, offsetter: Offsetter.Class)
	if table.find(self.offsetters, offsetter) then
		return
	end

	local added = false
	for ind, other in pairs(self.offsetters) do
		if other.Priority > offsetter.Priority then
			table.insert(self.offsetters, ind, offsetter)
			added = true
			break
		end
	end
	if not added then
		table.insert(self.offsetters, offsetter)
	end
end

function Camera.RemoveOffsetter(self: Class, offsetter: Offsetter.Class): boolean
	local ind = table.find(self.offsetters, offsetter)

	if not ind then
		return false
	end

	table.remove(self.offsetters, ind)

	return true
end

function Camera.ClearOffsetters(self: Class): {Offsetter.Class}
	local copy = table.clone(self.offsetters)

	table.clear(self.offsetters)

	return copy
end

function Camera.OnFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	
end

function Camera.ActiveFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	
end

function Camera.InactiveFrame(self: Class, deltaTime: number, frameIndex: number, uncontrollability: number)
	
end

function Camera.Destroy(self: Class)
	if self.destroyed then
		return
	end
	
	local ind = table.find(Camera.Cameras, self)
	if ind then
		table.remove(Camera.Cameras, ind)
	end
	
	self.cam:Destroy()
	self.destroyed = true
	self.onDestroy:Fire()
	task.defer(function()
		self.onDestroy:Destroy()
	end)
	self.cursorSettingsChanged:Destroy()
end

function Camera.CharacterDied(self: Class)
	
end

return Camera