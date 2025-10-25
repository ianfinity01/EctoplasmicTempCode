--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil =  require(ReplicatedStorage.Enums.Util)
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONSTANTS


-- SERVICE DEF
local TemplateService = {
	Name = "TemplateService",
	Client = {
		
	},
	
}

-- TYPEDEF
export type Service = typeof(TemplateService)

function TemplateService.KnitStart(self: Service)
	
end

return TemplateService