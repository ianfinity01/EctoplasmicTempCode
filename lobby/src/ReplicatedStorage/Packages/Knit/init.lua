--!strict
local RunService = game:GetService("RunService")
local server = require(script.KnitServer)
local client = require(script.KnitClient)

export type Service = server.Service
export type ClientService = client.Service
export type Controller = client.Controller

if RunService:IsServer() then	
	return server
else
	local KnitServer = script:FindFirstChild("KnitServer")
	if KnitServer and RunService:IsRunning() then
		KnitServer:Destroy()
	end

	return client
end