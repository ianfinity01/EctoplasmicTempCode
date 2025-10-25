--local p = script.Parent.Position
vel = Vector3.zero

local db = false
local interest = {}

game["Run Service"].Heartbeat:Connect(function()
	local v = script.Parent.AssemblyLinearVelocity --script.Parent.Position - p
	--p = script.Parent.Position
	if v.Magnitude < vel.Magnitude then
		local impactSize = (vel - v).Magnitude
		if impactSize > 0.5 then
			table.insert(interest,impactSize)
			spawn(function()
				wait(0.15)
				table.remove(interest, table.find(interest,impactSize))
			end)
		end
	end
	vel = v
end)

script.Parent.Touched:Connect(function()
	if not db then
		db = true
		local is = 0
		for i, v in pairs(interest) do
			if v > is then
				is = v
			end
		end
		
		if is > 0.5 then
			script.Parent.hit.Volume = math.clamp(is/5, 0.3, 1.5)
			script.Parent.hit:Play()
			wait(0.25)
			db = false
		else
			db = false
		end
	end
end)