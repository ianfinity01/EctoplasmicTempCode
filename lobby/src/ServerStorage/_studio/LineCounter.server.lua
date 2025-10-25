local s = {} :: {ModuleScript}
local function m(sc)
	if sc:IsA("ModuleScript") and not table.find(s, sc) then
		table.insert(s, sc)
	end
end

for _, sc in game.Selection:Get() do
	m(sc)
	for _, sc2 in sc:GetDescendants() do
		m(sc2)
	end
end

local count = 0
for _, sc in pairs(s) do
	local source = sc.Source
	local ind = string.find(source, "\n")
	while ind do
		count += 1
		ind = string.find(source, "\n", ind + 1)
	end
end

print(count)