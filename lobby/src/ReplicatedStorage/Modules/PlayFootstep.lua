--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

-- CONSTANTS
local Assets = ReplicatedStorage.Assets
local FootstepAssets = Assets.Sounds.Footsteps
local raycParams = RaycastParams.new()
raycParams.CollisionGroup = "Footstep"
raycParams.IgnoreWater = true
raycParams.FilterType = Enum.RaycastFilterType.Exclude

local MaterialMappings = {
	[Enum.Material.Snow] = {Folder = FootstepAssets.Snow, Volume = 1, Speed = 1},
	[Enum.Material.Neon] = {Folder = FootstepAssets.Metal_Auto, Volume = 1, Speed = 1},
	[Enum.Material.Plastic] = {Folder = FootstepAssets.Rubber, Volume = 1, Speed = 1},
	[Enum.Material.Ice] = {Folder = FootstepAssets.Tile, Volume = 1, Speed = 1},
	[Enum.Material.Mud] = {Folder = FootstepAssets.Mud, Volume = 1, Speed = 1},
	[Enum.Material.Air] = nil,
	[Enum.Material.Glass] = {Folder = FootstepAssets.Tile, Volume = 1, Speed = 1},
	[Enum.Material.Carpet] = {Folder = FootstepAssets.Bass, Volume = 2.4, Speed = 0.6},
	[Enum.Material.Rubber] = {Folder = FootstepAssets.Rubber, Volume = 1, Speed = 1},
	[Enum.Material.Foil] = {Folder = FootstepAssets.Metal_Grate, Volume = 1, Speed = 1},
	[Enum.Material.Rock] = {Folder = FootstepAssets.Concrete, Volume = 1, Speed = 1},
	[Enum.Material.Concrete] = {Folder = FootstepAssets.Concrete, Volume = 1, Speed = 1},
	[Enum.Material.Salt] = {Folder = FootstepAssets.Sand, Volume = 1, Speed = 1},
	[Enum.Material.Wood] = {Folder = FootstepAssets.Wood, Volume = 1, Speed = 1},
	[Enum.Material.Brick] = {Folder = FootstepAssets.Concrete, Volume = 1, Speed = 1},
	[Enum.Material.Grass] = {Folder = FootstepAssets.Grass, Volume = 1, Speed = 1},
	[Enum.Material.Sand] = {Folder = FootstepAssets.Sand, Volume = 1, Speed = 1},
	[Enum.Material.Metal] = {Folder = FootstepAssets.Metal_Auto, Volume = 1, Speed = 1},
	[Enum.Material.Slate] = {Folder = FootstepAssets.Concrete, Volume = 1, Speed = 1},
	[Enum.Material.Water] = nil,
	[Enum.Material.Basalt] = {Folder = FootstepAssets.Concrete, Volume = 1, Speed = 1},
	[Enum.Material.Fabric] = {Folder = FootstepAssets.Bass, Volume = 2.5, Speed = 0.75},
	[Enum.Material.Ground] = {Folder = FootstepAssets.Dirt, Volume = 1, Speed = 1},
	[Enum.Material.Marble] = {Folder = FootstepAssets.Tile, Volume = 1, Speed = 1},
	[Enum.Material.Pebble] = {Folder = FootstepAssets.Concrete, Volume = 1, Speed = 1},
	[Enum.Material.Asphalt] = {Folder = FootstepAssets.Concrete, Volume = 1, Speed = 1},
	[Enum.Material.Glacier] = {Folder = FootstepAssets.Tile, Volume = 1, Speed = 1},
	[Enum.Material.Granite] = {Folder = FootstepAssets.Concrete, Volume = 1, Speed = 1},
	[Enum.Material.Leather] = {Folder = FootstepAssets.Bass, Volume = 2.6, Speed = 0.6},
	[Enum.Material.Plaster] = {Folder = FootstepAssets.Concrete, Volume = 1, Speed = 1},
	[Enum.Material.Pavement] = {Folder = FootstepAssets.Concrete, Volume = 1, Speed = 1},
	[Enum.Material.Cardboard] = {Folder = FootstepAssets.Bass, Volume = 2.6, Speed = 0.7},
	[Enum.Material.Limestone] = {Folder = FootstepAssets.Concrete, Volume = 1, Speed = 1},
	[Enum.Material.Sandstone] = {Folder = FootstepAssets.Concrete, Volume = 1, Speed = 1},
	[Enum.Material.ForceField] = nil,
	[Enum.Material.LeafyGrass] = {Folder = FootstepAssets.Grass, Volume = 1, Speed = 1},
	[Enum.Material.WoodPlanks] = {Folder = FootstepAssets.Wood, Volume = 1, Speed = 1},
	[Enum.Material.Cobblestone] = {Folder = FootstepAssets.Concrete, Volume = 1, Speed = 1},
	[Enum.Material.CrackedLava] = {Folder = FootstepAssets.Concrete, Volume = 1, Speed = 1},
	[Enum.Material.CeramicTiles] = {Folder = FootstepAssets.Tile, Volume = 1, Speed = 1},
	[Enum.Material.DiamondPlate] = {Folder = FootstepAssets.Metal_Auto, Volume = 1, Speed = 1},
	[Enum.Material.RoofShingles] = {Folder = FootstepAssets.Concrete, Volume = 1, Speed = 1},
	[Enum.Material.ClayRoofTiles] = {Folder = FootstepAssets.Metal_Auto, Volume = 1, Speed = 1},
	[Enum.Material.SmoothPlastic] = {Folder = FootstepAssets.Rubber, Volume = 1, Speed = 1}
} :: {[Enum.Material]: soundFolder?}

type soundFolder = {
	Folder: Folder,
	Volume: number,
	Speed: number
}

function GetSoundsForFootstep(material: Enum.Material, inst: Instance)
	local dat = MaterialMappings[material]
	if not dat then
		return {}, 1, 1
	end

	local sounds = {}
	for _, sound in dat.Folder:GetChildren() do
		if not sound:IsA("Sound") then
			continue
		end

		table.insert(sounds, sound.SoundId)
	end

	return sounds, dat.Volume, dat.Speed
end

return function(player: Player, moveSpeed: number, attach: Attachment): AudioPlayer?
	local char = player.Character
	if not char then
		return nil
	end

	raycParams.FilterDescendantsInstances = {char}

	local result = game.Workspace:Raycast(attach.WorldPosition, -2.5 * Vector3.yAxis, raycParams)

	if not result then
		return nil
	end

	local sounds, vol, speed = GetSoundsForFootstep(result.Material, result.Instance)
	if #sounds == 0 then
		return nil
	end

	local sound = sounds[math.random(1, #sounds)]
	local audioPlayer = Instance.new("AudioPlayer", attach)
	audioPlayer.Volume = vol * 0.25 * math.clamp(moveSpeed/StarterPlayer.CharacterWalkSpeed, 0.5, 2)
	audioPlayer.PlaybackSpeed = speed
	audioPlayer.AssetId = sound

	return audioPlayer
end