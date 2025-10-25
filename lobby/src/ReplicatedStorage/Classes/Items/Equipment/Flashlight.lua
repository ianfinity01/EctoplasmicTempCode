--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local Players = game:GetService("Players")

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Items.Base.TieredItem)
local ItemClass = require(ReplicatedStorage.Classes.Core.Item)
local SyncedValue = require(ReplicatedStorage.Classes.Util.Net.SyncedValue)
local Speaker = require(ReplicatedStorage.Classes.Map.Speaker)
local Flickerer = require(ReplicatedStorage.Classes.Util.Flickerer)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONTROLLERS
local ViewmodelController = require(ReplicatedStorage.Controllers.ViewmodelController)

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local FlashlightStats = require(ReplicatedStorage.Data.ItemStats.Flashlight)
local ItemBase = require(ReplicatedStorage.Classes.Core.ItemBase)

-- CONSTANTS
local player = Players.LocalPlayer
local Assets = ReplicatedStorage.Assets

local Flashlight = {}
Flashlight.__index = Flashlight
Flashlight.AnimationsFolder = Assets.Animations.Items.Flashlight

setmetatable(Flashlight, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	On: SyncedValue.Class<boolean>,
	_toggleBttnConn: EventEmitter.Connection,
	_speaker: Speaker.Class,
	_clickSound: AudioPlayer,
	_toggleConn: EventEmitter.Connection,
	_toggleDb: boolean,
	_thirdSpotlight: SpotLight,
	_glassTextureId: string,
	_accessory: Model & {Joints: Folder},
	_accessorySpotLight: SpotLight,
	_nonViewmodelSpotlight: SpotLight?,
	_flickerer: Flickerer.Class
}, Flashlight)) & ParentClass.Class
export type Item = typeof(Flashlight) & ParentClass.Item

function Flashlight.new(model: ItemClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any}): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Flashlight._init(self: Class, model: ItemClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any})
	self._accessory = Assets.Models.Accessories.Flashlight:Clone()
	
	self._clickSound = (model :: Model&any).Handle.ClickSound
	self._speaker = Speaker.new((model :: Model&any).Handle, uuid.."_speaker", Enums.SoundGroup.SFX)
	self._speaker:Disable()
	self._speaker:AddInput(self._clickSound)
	self._toggleDb = false
	self._flickerer = Flickerer.new(self)
	
	ParentClass._init(self, model, uuid, plr, serialized)
	
	
	self._thirdSpotlight = (self._model :: Model&any).Handle.Light.SpotLight
	self._thirdSpotlight.Range = FlashlightStats[self._tier].Range
	self._thirdSpotlight.Angle = FlashlightStats[self._tier].Angle
	
	self._accessorySpotLight = (self._accessory :: Model&any).Handle.Light.SpotLight
	self._accessorySpotLight.Range = FlashlightStats[self._tier].Range
	self._accessorySpotLight.Angle = FlashlightStats[self._tier].Angle
	
	self._glassTextureId = (self._model :: Model&any).Glass.TextureID
	
	self.On = SyncedValue.new(self._uuid.."_on", not not serialized.On, function(_, plr, val)
		if plr ~= self:GetHolderPlayer() then
			return false
		end

		if typeof(val) ~= "boolean" then
			return false
		end

		return true, val
	end)
	
	self._toggleBttnConn = self:_createBind(Enums.KeyBind.UseItem, "Toggle Flashlight").pressed:Connect(function()
		self:Toggle()
	end)
	self._toggleConn = self.On.changed:Connect(function()
		self._toggleDb = true
		self._speaker:Enable()
		self._clickSound:Play()
		task.delay(self._clickSound.TimeLength + 0.1, function()
			self._speaker:Disable()
			self._toggleDb = false
		end)
	end)
end

function Flashlight.Toggle(self: Class)
	if self._toggleDb then
		return
	end

	if self._equipped and self._viewmodel then
		self:LoadAnimation("Click"):Play()
	end
	self.On:Set(not self.On:Get())
end

function Flashlight._createViewmodel(self: Class)
	ParentClass._createViewmodel(self)
	
	if not self._viewmodel then
		return
	end
	
	local light: SpotLight = (self._viewmodel :: Model&any).Handle.Light.SpotLight
	light.Range = FlashlightStats[self._tier].Range
	light.Angle = FlashlightStats[self._tier].Angle
end

function Flashlight.UpdateAccessory(self: Class)
	if self:IsHeld() and self._holder and not self._equipped then
		self._accessory.Parent = self._holder
		for _, joint in self._accessory.Joints:GetChildren() do
			if not joint:IsA("JointInstance") then
				continue
			end
			
			local target = self._holder:FindFirstChild(joint.Name)
			if not target or not target:IsA("BasePart") then
				joint.Part0 = nil
				continue
			end
			
			joint.Part0 = target
		end
	else
		local folder = ReplicatedStorage:FindFirstChild("HiddenAccessories")
		if not folder then
			folder = Instance.new("Folder", ReplicatedStorage)
			folder.Name = "HiddenAccessories"
		end
		self._accessory.Parent = folder
	end
end

function Flashlight._holderChanged(self: Class, holder: ItemBase.CharacterModel?)	
	ItemBase._holderChanged(self, holder)
	
	self:UpdateAccessory()
	
	if holder and holder == player.Character and not self._nonViewmodelSpotlight then
		local light = Instance.new("SpotLight", ViewmodelController:GetCamLightPart())
		light.Shadows = true
		
		self._nonViewmodelSpotlight = light
		
		light.Range = FlashlightStats[self._tier].Range
		light.Angle = FlashlightStats[self._tier].Angle
	elseif self._nonViewmodelSpotlight then
		self._nonViewmodelSpotlight:Destroy()
		self._nonViewmodelSpotlight = nil
	end
	
	self._speaker:SetParent((holder and holder:FindFirstChild("HumanoidRootPart")) or (self._model :: Model&any).Handle)
end

function Flashlight.OnFrame(self: Class)
	if self._viewmodel then
		(self._viewmodel :: Model&any).Handle.Light.SpotLight.Brightness = FlashlightStats[self._tier].Brightness * self._flickerer:GetValue();
		(self._viewmodel :: Model&any).Handle.Light.SpotLight.Enabled = self.On:Get()
	end
	self._thirdSpotlight.Enabled = (not self._equipped or (not self._viewmodel and self:IsCharacterVisible())) and self.On:Get() 
	self._thirdSpotlight.Brightness = FlashlightStats[self._tier].Brightness * self._flickerer:GetValue();
	(self._model :: Model&any).Glass.TextureID = self._thirdSpotlight.Enabled and "" or self._glassTextureId
	
	self._accessorySpotLight.Enabled = self:IsCharacterVisible() and not self._equipped and self.On:Get();
	self._accessorySpotLight.Brightness = FlashlightStats[self._tier].Brightness * self._flickerer:GetValue();
	(self._accessory :: Model&any).Glass.TextureID = self._accessorySpotLight.Enabled and "" or self._glassTextureId
	
	if self._nonViewmodelSpotlight then
		self._nonViewmodelSpotlight.Enabled = (self:ImHolding() and not self:IsCharacterVisible()) and not self._equipped and self.On:Get()
		self._nonViewmodelSpotlight.Brightness = FlashlightStats[self._tier].Brightness * self._flickerer:GetValue();
	end
end

function Flashlight.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end
	
	ParentClass.Equip(self)
	
	self:UpdateAccessory()
end

function Flashlight.SerializeValues(self: Class)
	local ret = ParentClass.SerializeValues(self)
	ret.On = self.On:Get()

	return ret
end

function Flashlight.Unequip(self: Class)
	if not self._equipped then
		return
	end
	
	ParentClass.Unequip(self)
	
	self:UpdateAccessory()
end

function Flashlight.Destroy(self: Class)
	self.On:Destroy()
	self._toggleConn:Disconnect()
	self._toggleBttnConn:Disconnect()
	self._accessory:Destroy()
	self._flickerer:Destroy()
	self._speaker:Destroy()
	if self._nonViewmodelSpotlight then
		self._nonViewmodelSpotlight:Destroy()
		self._nonViewmodelSpotlight = nil
	end
	
	ParentClass.Destroy(self)
end

return Flashlight