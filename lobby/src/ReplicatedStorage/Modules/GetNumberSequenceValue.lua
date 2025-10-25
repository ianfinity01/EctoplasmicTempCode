--!strict
return function(sequence: NumberSequence | ColorSequence, t: number): number|Color3
	t = math.clamp(t, 0, 1)
	local keypoints = sequence.Keypoints
	for ind = 1, #keypoints do
		local keyp = keypoints[ind]
		if keyp.Time == t then
			return keyp.Value
		elseif keyp.Time > t then
			local prev = keypoints[ind - 1]
			if not prev then
				return keyp.Value
			end
			
			local a = (t - prev.Time)/(keyp.Time - prev.Time)
			if typeof(prev) == "NumberSequenceKeypoint" then
				return ((keyp.Value :: number) - prev.Value)*a + prev.Value
			else
				return prev.Value:Lerp(keyp.Value :: Color3, a)
			end
		end
	end
	
	return keypoints[#keypoints].Value
end