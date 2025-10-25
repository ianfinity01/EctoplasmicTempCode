return function(t1: any, t2: any): boolean
	if typeof(t1) ~= "table" or typeof(t2) ~= "table" then
		return t1 == t2
	end
	
	if t1 == t2 then
		return true
	end
	
	if #t1 ~= #t2 then
		return false
	end
	
	local len = 0
	for i, v in t1 do
		len += 1
		if t2[i] ~= v then
			return false
		end
	end
	
	local len2 = 0
	for i, v in t2 do
		len2 += 1
	end
	
	return len == len2
end