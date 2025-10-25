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
local RealmService = {
	Name = "RealmService",
	Client = {
		CurrentRealm = Knit.CreateProperty(Enums.Realm.Alive)
	},

}

-- TYPEDEF
export type Service = typeof(RealmService)

function RealmService.KnitStart(self: Service)

end

return RealmService