local data = loadstring(game.ServerStorage._studio.RAW_MAPPINGS.Source)()
local entries = {}
for i = 1, #data[1] do
	local entry = `["{data[1][i]}"] = "{data[2][i]}"`
	table.insert(entries, entry)
end
local newSc = Instance.new("ModuleScript", game.ReplicatedStorage)
newSc.Source = `return \{\n\t{table.concat(entries, ",\n\t")}\n\}`