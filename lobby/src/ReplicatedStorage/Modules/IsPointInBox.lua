--!strict
--[[
Parameters: Vector3 (the point to check if is in the box), CFrame (the CFrame of the center of the box), Vector3 (the size of the box)
Returns: Boolean (true if the point is in the box, false if not)
]]
return function(point: Vector3, boxCF: CFrame, boxSize: Vector3): boolean
	local rel = boxCF:PointToObjectSpace(point)
	return (math.abs(rel.X) <= boxSize.X / 2)
		and (math.abs(rel.Y) <= boxSize.Y / 2)
		and (math.abs(rel.Z) <= boxSize.Z / 2)
end