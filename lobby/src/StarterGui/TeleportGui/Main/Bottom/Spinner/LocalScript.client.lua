game["Run Service"].RenderStepped:Connect(function(dt)
	local v = (math.sin(tick()/1.5)+2)*90
	script.Parent.SpinnerInner.Rotation += v/1.25 * dt
	script.Parent.SpinnerOuter.Rotation -= v * dt
end)