local x, y = 1, 0
local maxX = 20

for _, mat in game.MaterialService:GetDescendants() do
	if mat:IsA("MaterialVariant") then
		local part = game.Workspace.Mats.Part:Clone()
		part.Name = mat.Name
		part.Parent = game.Workspace.Mats
		part.Position = game.Workspace.Mats.Part.Position + part.Size * Vector3.new(x, 0, y)
		x += 1
		if x == maxX then
			x = 0
			y += 1
		end
		
		part.Material = mat.BaseMaterial
		part.MaterialVariant = mat.Name
	end
end