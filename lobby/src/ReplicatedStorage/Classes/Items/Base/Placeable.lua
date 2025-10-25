--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Items.Base.TieredItem)
local Inventory = require(ReplicatedStorage.Classes.Core.Inventory)
local Item = require(ReplicatedStorage.Classes.Core.Item)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ReplicatedValue = require(ReplicatedStorage.Classes.Util.Net.ReplicatedValue)

-- CONTROLLERS
local CameraController = require(ReplicatedStorage.Controllers.CameraController)
local KeybindController = require(ReplicatedStorage.Controllers.KeyBindController)

-- CONSTANTS
local Assets = ReplicatedStorage.Assets
local placeRaycParams = RaycastParams.new()
local placeOverlapParams = OverlapParams.new()
local spaceCheck = Instance.new("Part", script)
local player = Players.LocalPlayer

placeRaycParams.CollisionGroup = "Interact"
placeRaycParams.IgnoreWater = true
placeRaycParams.RespectCanCollide = true
placeRaycParams.FilterType = Enum.RaycastFilterType.Exclude

placeOverlapParams.CollisionGroup = "Interact"
placeOverlapParams.RespectCanCollide = true
placeOverlapParams.MaxParts = 1
placeOverlapParams.FilterType = Enum.RaycastFilterType.Exclude

spaceCheck.Name = "SpaceChecker"

local Placeable = {}
Placeable.__index = Placeable
Placeable.Config = {
	PlaceColor = Color3.new(0.2, 0.8, 0.2),
	CannotPlaceColor = Color3.new(0.8, 0.2, 0.2),
	PlaceDistance = 7,
	RotationSensitivity = 7.5
}

setmetatable(Placeable, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_placeBind: Item.Bind,
	_startPlaceConn: EventEmitter.Connection,
	_endPlaceConn: EventEmitter.Connection,
	_placing: boolean,
	_preview: Model?,
	_rotAngle: number,
	_canPlace: boolean,
	_inputConn: RBXScriptConnection,
	_placed: ReplicatedValue.Class<boolean>
}, Placeable)) & ParentClass.Class
export type Item = typeof(Placeable) & ParentClass.Item
export type ItemModel = ParentClass.ItemModel

function Placeable.new(): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Placeable._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, values: {[string]: any})
	if values.Placed == nil then
		error("Attempt to create a placeable objection without Placed value in passed data")
	end
	self._placed = ReplicatedValue.new(uuid.."_placed", values.Placed, false)
	
	ParentClass._init(self, model, uuid, plr, values)
	
	self._placing = false
	self._canPlace = false
	self._rotAngle = 0
	self._placeBind = self:_createBind(Enums.KeyBind.UseItem, "(Hold) Place")
	self._endPlaceConn = self._placeBind.released:Connect(function()
		self:EndPlace()
	end)
	self._startPlaceConn = self._placeBind.pressed:Connect(function()
		self:BeginPlace()
	end)
	
	self._inputConn = UserInputService.InputChanged:Connect(function(obj: InputObject, proc)
		if proc then
			return
		end
		
		if not self._placing then
			return
		end
		
		self._rotAngle += obj.Position.Z * self.Config.RotationSensitivity
	end)
end

function Placeable.BeginPlace(self: Class)
	if self._placing then
		return
	end
	
	self._rotAngle = 0
	self:_createPreview()
	
	self._placeBind:SetText("(Release) Place")
	
	self._placing = true
end

function Placeable.EndPlace(self: Class)
	if not self._placing then
		return
	end
	
	if self._preview then
		local primary = self._preview.PrimaryPart
		if self._canPlace and primary then
			local ItemService = Knit.GetService("ItemService")
			ItemService:PlaceItem(primary.CFrame)
		end
		
		self._preview:Destroy()
		self._preview = nil
	end
	
	self._placeBind:SetText("(Hold) Place")
	
	self._placing = false
	self._canPlace = false
end

function Placeable.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end
	
	ParentClass.Equip(self)
	
	if self:ImHolding() then

	end
end

function Placeable.OnFrame(self: Class, dt: number)
	ParentClass.OnFrame(self, dt)

	local preview = self._preview
	if not preview then
		return
	end
	
	local cam = game.Workspace.CurrentCamera
	local boundingCF, boundingSize = preview:GetBoundingBox()
	local rotation = CFrame.fromOrientation(0, math.rad(self._rotAngle), 0)
	local rel = boundingCF:ToObjectSpace(preview:GetPivot())
	
	placeRaycParams.FilterDescendantsInstances = {player.Character}
	placeOverlapParams.FilterDescendantsInstances = placeRaycParams.FilterDescendantsInstances
	
	local result = game.Workspace:Blockcast(
		rotation + cam.CFrame.Position,
		boundingSize,
		cam.CFrame.LookVector*self.Config.PlaceDistance,
		placeRaycParams
	)
	
	self._canPlace = false
	
	if not result then
		preview:PivotTo(
			(rotation + cam.CFrame.Position + cam.CFrame.LookVector*self.Config.PlaceDistance):ToWorldSpace(rel)
		)
	else
		local target = rotation + cam.CFrame.Position + cam.CFrame.LookVector*result.Distance
		preview:PivotTo(
			target:ToWorldSpace(rel)
		)
		
		spaceCheck.CFrame = target
		spaceCheck.Size = boundingSize - Vector3.new(0.05, 0.15, 0.05)
		local prts = game.Workspace:GetPartsInPart(spaceCheck, placeOverlapParams)
		
		if not prts or #prts == 0 then
			self._canPlace = true
		end
	end
	
	for _, prt in preview:GetDescendants() do
		if prt:IsA("BasePart") then
			prt.Color = self._canPlace and self.Config.PlaceColor or self.Config.CannotPlaceColor
		end
	end
end

function Placeable._createPreview(self: Class)
	if self._preview then
		self._preview:Destroy()
	end
	
	local preview = self._model:Clone()
	self._preview = preview
	preview.Parent = game.Workspace.CurrentCamera
	preview.Joints:Destroy()
	local primaryPart = preview.PrimaryPart or preview:FindFirstChild("Handle") :: BasePart
	if not primaryPart then
		error("No primary part on item model "..preview.Name)
	end

	preview.PrimaryPart = primaryPart
	local connectedParts = primaryPart:GetConnectedParts(true)
	for _, prt in preview:GetDescendants() do
		if not prt:IsA("BasePart") then
			continue
		end

		if not table.find(connectedParts, prt) then
			prt:Destroy()
			continue
		end

		prt.Material = Enum.Material.ForceField
		prt.MaterialVariant = ""

		if prt:IsA("MeshPart") then
			prt.TextureID = ""
		end

		for _, descendant in prt:GetDescendants() do
			if descendant:IsA("Decal") or descendant:IsA("Texture") or descendant:IsA("SurfaceGui") then
				descendant:Destroy()
				continue
			end

			if descendant:IsA("SpecialMesh") then
				descendant.TextureId = ""
			end
		end

		prt.Transparency = 0.5
		prt.CanCollide = false
		prt.CanTouch = false
		prt.CanQuery = false
		prt.Color = self.Config.CannotPlaceColor
	end
	
	primaryPart.Anchored = true
	
	return preview
end

function Placeable.Unequip(self: Class)
	if not self._equipped then
		return
	end
	
	ParentClass.Unequip(self)
	
	self:EndPlace()
end

function Placeable.Destroy(self: Class)
	ParentClass.Destroy(self)
	
	self._placed:Destroy()
	
	self._endPlaceConn:Disconnect()
	self._startPlaceConn:Disconnect()
	self._inputConn:Disconnect()
end

function Placeable.SerializeValues(self: Class)
	local ret = ParentClass.SerializeValues(self)
	ret.Placed = self._placed:Get()

	return ret
end

return Placeable