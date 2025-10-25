--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)

local CameraOffsetter = {}
CameraOffsetter.__index = CameraOffsetter
CameraOffsetter.Priority = Enums.CameraOfsetterPriority.External
setmetatable(CameraOffsetter, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{

}, CameraOffsetter)) & ParentClass.Class

function CameraOffsetter.new(): Class
	error(`Attempt to create object of abstract class {script.Name}.`)
end

function CameraOffsetter._init(self: Class)
	ParentClass._init(self)
end

function CameraOffsetter.Transform(self: Class, camera: any, cf: CFrame, deltaTime: number, frameIndex: number): CFrame	
	return cf
end

return CameraOffsetter