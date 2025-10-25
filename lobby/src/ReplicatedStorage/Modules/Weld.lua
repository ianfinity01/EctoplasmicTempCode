return function(part0: BasePart, part1: BasePart)
	local weld = Instance.new("Weld", part0)
	weld.Name = part1.Name
	weld.C0 = part0.CFrame:Inverse()
	weld.C1 = part1.CFrame:Inverse()
	weld.Part0 = part0
	weld.Part1 = part1
end