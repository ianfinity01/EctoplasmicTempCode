return function(floorID: string|number?): number
	if not floorID then
		return 0
	end
	
	if typeof(floorID) == "number" then
		return floorID
	end
	
	for i = 1, string.len(floorID) do
		local letter = string.sub(floorID, i, i)
		if tonumber(letter) then
			return tonumber(string.sub(floorID, i)) or 0
		end
	end
	
	return 0
end