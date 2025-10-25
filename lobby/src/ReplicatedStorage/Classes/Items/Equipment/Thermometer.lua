--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local Players = game:GetService("Players")

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Items.Base.TieredItem)
local ItemClass = require(ReplicatedStorage.Classes.Core.Item)
local SyncedValue = require(ReplicatedStorage.Classes.Util.Net.SyncedValue)
local ReplicatedValue = require(ReplicatedStorage.Classes.Util.Net.ReplicatedValue)
local Speaker = require(ReplicatedStorage.Classes.Map.Speaker)
local Flickerer = require(ReplicatedStorage.Classes.Util.Flickerer)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ItemBase = require(ReplicatedStorage.Classes.Core.ItemBase)

-- CONTROLLERS
local ViewmodelController = require(ReplicatedStorage.Controllers.ViewmodelController)
local SettingsController = require(ReplicatedStorage.Controllers.SettingsController)

-- MODULES
local Enums = require(ReplicatedStorage.Enums)
local EnumUtil = require(ReplicatedStorage.Enums.Util)
local ThermometerStats = require(ReplicatedStorage.Data.ItemStats.Thermometer)
local TemperatureConversion = require(ReplicatedStorage.Modules.TempConversions)

-- CONSTANTS
local player = Players.LocalPlayer
local Assets = ReplicatedStorage.Assets
local USE_COOLDOWN = 5
local EMPTY_TEMPERATURE = -999

local Thermometer = {}
Thermometer.__index = Thermometer
Thermometer.AnimationsFolder = Assets.Animations.Items.Thermometer

setmetatable(Thermometer, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	Reading: SyncedValue.Class<boolean>,
	Mode: SyncedValue.Class<number>,
	Temperature: ReplicatedValue.Class<number>,
	_useBttnConn: EventEmitter.Connection,
	_stopUseBttnConn: EventEmitter.Connection,
	_modeBttnConn: EventEmitter.Connection?,
	_speaker: Speaker.Class,
	_beepSound: AudioPlayer,
	_readingConn: EventEmitter.Connection,
	_flickerer: Flickerer.Class,
	_readBeepClock: number,
	_useCooldown: boolean
}, Thermometer)) & ParentClass.Class
export type Item = typeof(Thermometer) & ParentClass.Item

function Thermometer.new(model: ItemClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any}): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Thermometer._init(self: Class, model: ItemClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any})	
	self._beepSound = (model :: Model&any).Handle.Beep
	self._speaker = Speaker.new((model :: Model&any).Handle, uuid.."_speaker", Enums.SoundGroup.SFX)
	self._speaker:AddInput(self._beepSound)
	self._readBeepClock = 0
	self._flickerer = Flickerer.new(self)
	self._useCooldown = false
	
	ParentClass._init(self, model, uuid, plr, serialized)
	
	self.Reading = SyncedValue.new(self._uuid.."_reading", not not serialized.Reading, function(_, plr, val)
		if plr ~= self:GetHolderPlayer() then
			return false
		end

		if typeof(val) ~= "boolean" then
			return false
		end

		return true, val
	end)
	
	self.Mode = SyncedValue.new(self._uuid.."_mode", serialized.Mode, function(_, plr, val)
		if plr ~= self:GetHolderPlayer() then
			return false
		end
		
		if ThermometerStats[self._tier].AvgOnly then
			return false
		end

		if not EnumUtil.IsValid(Enums.ThermometerMode, val) then
			return false
		end

		return true, val
	end)
	
	self.Temperature = ReplicatedValue.new(self._uuid.."_temp", serialized.Temperature)
	
	local useBind = self:_createBind(Enums.KeyBind.UseItem, "Read Temperature")
	self._useBttnConn = useBind.pressed:Connect(function()
		self:StartUse()
	end)
	self._stopUseBttnConn = useBind.released:Connect(function()
		self:EndUse()
	end)
	if not ThermometerStats[self._tier].AvgOnly then
		self._modeBttnConn = self:_createBind(Enums.KeyBind.SecondaryUseItem, "Change Read Mode").pressed:Connect(function()
			self:ToggleMode()
		end)
	end
	self._readingConn = self.Reading.changed:Connect(function()
		self._readBeepClock = 0
		if self.Reading:Get() then
			self._speaker:Enable()
		else
			self._speaker:Disable()
			self._useCooldown = true
			task.delay(USE_COOLDOWN, function()
				self._useCooldown = false
			end)
		end
	end)
end

function Thermometer.StartUse(self: Class)
	if self._useCooldown then
		return
	end
	
	self.Reading:Set(true)
end

function Thermometer.EndUse(self: Class)
	self.Reading:Set(false)
end

function Thermometer.ToggleMode(self: Class)
	if ThermometerStats[self._tier].AvgOnly then
		return
	else
		if self.Mode:Get() == Enums.ThermometerMode.Min then
			self.Mode:Set(Enums.ThermometerMode.Avg)
		elseif self.Mode:Get() == Enums.ThermometerMode.Avg then
			self.Mode:Set(Enums.ThermometerMode.Max)
		else
			self.Mode:Set(Enums.ThermometerMode.Min)
		end
	end
end


function Thermometer._holderChanged(self: Class, holder: ItemBase.CharacterModel?)	
	ItemBase._holderChanged(self, holder)
	
	self._speaker:SetParent((holder and holder:FindFirstChild("HumanoidRootPart")) or (self._model :: Model&any).Handle)
end

function Thermometer.OnFrame(self: Class, dt: number)
	if self._viewmodel then
		local screen = (self._viewmodel :: Model&any).ScreenPart.Screen
		screen.Min.Fill.Visible = self.Mode:Get() == Enums.ThermometerMode.Min
		screen.Avg.Fill.Visible = self.Mode:Get() == Enums.ThermometerMode.Avg
		screen.Max.Fill.Visible = self.Mode:Get() == Enums.ThermometerMode.Max
		
		screen.Mode.Text = string.upper(EnumUtil.GetItemName(Enums.ThermometerMode, self.Mode:Get()))
		
		if not self._useCooldown and not self.Reading:Get() then
			screen.Temperature.Text = ''
		elseif self.Temperature:Get() == EMPTY_TEMPERATURE or self.Reading:Get() then
			screen.Temperature.Text = `__°`
		else
			local Settings = SettingsController:GetSettings()
			local temperatureUnits = Settings:Get(Enums.SettingsKey.TemperatureUnits)
			local convertedTemperature = TemperatureConversion:Convert(self.Temperature:Get(), Enums.TemperatureUnits.Fahrenheit, temperatureUnits)
			screen.Temperature.Text = `{math.round(convertedTemperature)}°`
		end
		--(self._viewmodel :: Model&any).Handle
	end

	if self.Reading:Get() then
		self._readBeepClock -= dt
		local beep = false
		while self._readBeepClock <= 0 do
			beep = true
			self._readBeepClock += 1/ThermometerStats[self._tier].Rate
		end
		if beep then
			self._beepSound:Play()
		end
	end
end

function Thermometer.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end
	
	ParentClass.Equip(self)
end

function Thermometer.SerializeValues(self: Class)
	local ret = ParentClass.SerializeValues(self)
	ret.Reading = self.Reading:Get()
	ret.Mode = self.Mode:Get()
	ret.Temperature = self.Temperature:Get()

	return ret
end

function Thermometer.Unequip(self: Class)
	if not self._equipped then
		return
	end
	
	ParentClass.Unequip(self)
end

function Thermometer.Destroy(self: Class)
	self.Reading:Destroy()
	self.Mode:Destroy()
	
	self._useBttnConn:Disconnect()
	self._stopUseBttnConn:Disconnect()
	if self._modeBttnConn then
		self._modeBttnConn:Disconnect()
	end
	self._speaker:Destroy()
	self._readingConn:Disconnect()
	self._flickerer:Destroy()


	
	ParentClass.Destroy(self)
end

return Thermometer