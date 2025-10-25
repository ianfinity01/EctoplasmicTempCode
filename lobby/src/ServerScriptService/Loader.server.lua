local ReplicatedStorage = game:GetService("ReplicatedStorage")

for _, room in ReplicatedStorage.CulledRooms:GetChildren() do
	room.Parent = game.Workspace.Rooms
end

for _, room in game.Workspace.Rooms:GetChildren() do
	if not tonumber(room.Name) then
		continue
	end
	
	local folder = Instance.new("Folder", ReplicatedStorage.CulledRooms)
	folder.Name = room.Name
	room.Environment.Parent = folder
	room.Lights.Parent = folder
	room.Props.Parent = folder
end

local Knit = require(ReplicatedStorage.Packages.Knit)

for _, service in pairs(game.ServerScriptService.Services:GetDescendants()) do
	if service:IsA("ModuleScript") then
		local mod = require(service)
		Knit.CreateService(mod)
	end
end

Knit.Start():catch(warn):await()

game.Workspace:SetAttribute("ServerPrepared", true)