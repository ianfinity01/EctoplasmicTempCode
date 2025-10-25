-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ContentProvider = game:GetService("ContentProvider")
local TeleportService = game:GetService("TeleportService")

-- CONSTANTS
local player = Players.LocalPlayer
local playerGui = player.PlayerGui
local loadingGui = script.Loading

-- INITIALIZATION

loadingGui.Parent = playerGui
loadingGui.Enabled = true

local arriving = TeleportService:GetArrivingTeleportGui()
if arriving then
	loadingGui:Destroy()
	loadingGui.Enabled = false
	loadingGui = arriving
	loadingGui.Parent = playerGui
	loadingGui.Enabled = true
end

ReplicatedFirst:RemoveDefaultLoadingScreen()

if not game:IsLoaded() then game.Loaded:Wait() end

local Knit = require(ReplicatedStorage.Packages.Knit)

for _, controller in ReplicatedStorage.Controllers:GetDescendants() do
	if controller:IsA("ModuleScript") then
		local module = require(controller)
		Knit.CreateController(module)
		if typeof(module.BeforeLoaded) == "function" then
			module:BeforeLoaded()
		end
	end
end


local preloadItems = {}
local preloadCount = 0
local forceFinish = nil

for _, d in game:GetDescendants() do
	pcall(function()
		if d:IsA("ImageLabel") then
			table.insert(preloadItems, d.Image)
		elseif d:IsA("MeshPart") then
			table.insert(preloadItems, d)
		elseif d:IsA("SurfaceAppearance") then
			table.insert(preloadItems, d)
		end
	end)
end

for _, item in preloadItems do
	task.spawn(function()
		local s, e = pcall(function()
			ContentProvider:PreloadAsync({item})
		end)
		if not s then
			warn("Preloading error: "..e)
		end
		preloadCount += 1
		
		if not forceFinish and preloadCount >= #preloadItems * 0.9 then
			forceFinish = tick() + 5
		end
	end)
end

repeat wait() until game.Workspace:GetAttribute("ServerPrepared") and (preloadCount == #preloadItems or (forceFinish and forceFinish > tick()))
Knit.Start():catch(warn):await()

loadingGui.Enabled = false