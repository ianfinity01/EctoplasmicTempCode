--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CONSTANTS
local player = Players.LocalPlayer

-- INITIALIZATION


-- CONTROLLER DEF
local TemplateController = {
	Name = "TemplateController"
}

-- TYPE DEF
export type Controller = typeof(TemplateController)

function TemplateController.KnitStart(self: Controller)

end

return TemplateController