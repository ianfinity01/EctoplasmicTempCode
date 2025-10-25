--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local HTTPService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.ItemBase)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ReplicatedValue = require(ReplicatedStorage.Classes.Util.Net.ReplicatedValue)
local KeyBind = require(ReplicatedStorage.Classes.Core.KeyBind)
local LockManager = require(ReplicatedStorage.Classes.Util.LockManager)
local Camera = require(ReplicatedStorage.Classes.Core.Camera)

-- CONTROLLERS
local ViewmodelController = require(ReplicatedStorage.Controllers.ViewmodelController)
local KeyBindController = require(ReplicatedStorage.Controllers.KeyBindController)
local InteractionTextController = require(ReplicatedStorage.Controllers.InteractionTextController)
local CameraController = require(ReplicatedStorage.Controllers.CameraController)

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CONSTANTS
local Assets = ReplicatedStorage.Assets

local Item = {}
Item.__index = Item

local Bind = {}
Bind.__index = Bind

setmetatable(Item, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_viewmodel: ViewmodelController.ViewmodelItem?,
	_anims: {AnimationTrack},
	_animDestroyingConns: {[AnimationTrack]: RBXScriptConnection},
	viewmodelChanged: EventEmitter.Class<ViewmodelController.ViewmodelItem?>,
	equipping: boolean,
	_equipStopConn: RBXScriptConnection?,
	_equipTimeConn: RBXScriptConnection?,
	_frameConn: RBXScriptConnection,
	_equipAnim: AnimationTrack?,
	localHeld: boolean,
	_serverAnimConns: {[string]: {Conn: RBXScriptConnection?, Callback: (AnimationTrack)->()}},
	_binds: {[Enums.KeyBind]: Bind},
	_serverEquipped: ReplicatedValue.Class<boolean>,
	_serverEquipChannged: EventEmitter.Connection,
	_hideViewmodel: LockManager.Class,
	_hideConn: EventEmitter.Connection,
	_introHide: LockManager.Lock?
}, Item)) & ParentClass.Class
export type Item = typeof(Item) & ParentClass.ItemBase

export type Bind = typeof(setmetatable({}::{
	_text: InteractionTextController.Text,
	_bind: KeyBind.Class,
	_item: Class,
	_enabled: boolean,
	pressed: EventEmitter.Class<>,
	released: EventEmitter.Class<>,
	_pressConn: EventEmitter.Connection,
	_releaseConn: EventEmitter.Connection
}, Bind))

export type ItemModel = ParentClass.ItemModel

function Item.new(model: ParentClass.ItemModel, uuid: string, holderPlr: Player?, serializedValues: {[string]: any}): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Item._init(self: Class, model: ParentClass.ItemModel, uuid: string, holderPlr: Player?, serializedValues: {[string]: any})	
	self.viewmodelChanged = EventEmitter.new()
	self.equipping = false
	self.localHeld = false
	self._anims = {}
	self._animDestroyingConns = {}
	self._binds = {}
	self._serverAnimConns = {}

	ParentClass._init(self, model, uuid, holderPlr, serializedValues)
	
	self._hideViewmodel = LockManager.new()
	self._hideConn = self._hideViewmodel.changed:Connect(function()
		if not self._equipped or not self:ImHolding() then
			return
		end
		
		ViewmodelController._itemHidden = self._hideViewmodel:IsLocked()
	end)
	self._serverEquipped = ReplicatedValue.new(uuid.."_serverEquipped", serializedValues.Equipped)
	
	if not self:ImHolding() and self._serverEquipped:Get() then
		self:Equip()
	end
	
	self._serverEquipChannged = self._serverEquipped.changed:Connect(function()
		if self:ImHolding() then
			return
		end
		
		if self._serverEquipped:Get() then
			self:Equip()
		else
			self:Unequip()
		end
	end)

	self._frameConn = RunService.RenderStepped:Connect(function(dt)
		self:OnFrame(dt)
	end)
end

function Item.GetPickupText(self: Class): string
	return `Pickup {self._model.Name}`
end

function Item._clearViewmodel(self: Class)
	if not self._viewmodel then
		return
	end

	if ViewmodelController:GetViewmodelItem() == self._viewmodel :: ViewmodelController.ViewmodelItem? then
		ViewmodelController:_removeViewmodel()
	else
		self._viewmodel:Destroy()
	end

	self._viewmodel = nil
	self.viewmodelChanged:Fire(nil)
end

function Item.OnFrame(self: Class, dt: number)

end

function Item._createViewmodel(self: Class): ViewmodelController.ViewmodelItem
	local _, viewmodel = ViewmodelController:_createViewmodel(self._model.Name)
	self._viewmodel = viewmodel
	self.viewmodelChanged:Fire(self._viewmodel)
	return viewmodel
end

function Item._connectAnim(self: Class, id: string)
	if not self._serverAnimConns[id] then
		return
	end
	
	if self._holder then
		local animator = self._holder.Humanoid.Animator
		local callback = self._serverAnimConns[id].Callback
		
		if not self._serverAnimConns[id].Conn then
			self._serverAnimConns[id].Conn = animator.AnimationPlayed:Connect(function(track)
				if track.Animation and track.Animation.AnimationId == id then
					callback(track)
				end
			end)
			
			for _, track in animator:GetPlayingAnimationTracks() do
				if track.Animation and track.Animation.AnimationId == id then
					task.spawn(function()
						callback(track)
					end)
				end
			end
		end
	else
		local conn = self._serverAnimConns[id].Conn
		if conn then
			conn:Disconnect()
			self._serverAnimConns[id].Conn = nil
		end
	end
end

function Item.ConnectServerAnimPlay(self: Class, id: string, callback: (AnimationTrack)->())
	if self._serverAnimConns[id] then
		error("ANIMATION ALREADY BEING LISTENED TO")
	end
	
	self._serverAnimConns[id] = {
		Callback = callback
	}
	
	self:_connectAnim(id)
end

function Item.LoadAnimation(self: Class, name: string): AnimationTrack
	local firstFolder = self.AnimationsFolder:FindFirstChild("First")
	local anim = firstFolder and firstFolder:FindFirstChild(name) or Item.AnimationsFolder.First:FindFirstChild(name)

	if not anim then
		error("Invalid animation name, "..tostring(name))
	end

	local CHANCE_PREFIX = "Chance_"
	for _, chanceAnim in anim:GetChildren() do
		if not chanceAnim:IsA("Animation") then
			continue
		end

		if chanceAnim.Name:sub(1, CHANCE_PREFIX:len()) == CHANCE_PREFIX then
			local chance = tonumber(chanceAnim.Name:sub(CHANCE_PREFIX:len() + 1))

			if not chance then
				continue
			end

			if math.random() <= chance then
				anim = chanceAnim
			end
		end
	end

	if not self._viewmodel then
		error("Cannot load a first person animation if there is no viewmodel!")
	end

	local track = ViewmodelController:LoadAnimation(anim)
	table.insert(self._anims, track)

	self._animDestroyingConns[track] = track.Destroying:Once(function()
		local ind = table.find(self._anims, track)
		if ind then
			table.remove(self._anims, ind)
		end

		self._animDestroyingConns[track] = nil
	end)

	return track
end

function Item.IsCharacterVisible(self: Class): boolean
	if not self:ImHolding() then
		return true
	end
	local cam = (CameraController.CurrentCamera or CameraController.MainCamera) :: Camera.Class
	return not cam.HideCharacter
end

function Item.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end

	ParentClass.Equip(self)

	if self:ImHolding() then
		self.localHeld = true
		ViewmodelController._itemHidden = true
		self._introHide = self._hideViewmodel:AddLock()
		self:_createViewmodel()

		self.equipping = true
		local equip = self:LoadAnimation("Equip")
		self._equipAnim = equip
		equip:Play(0)

		self._equipStopConn = equip.Ended:Once(function()
			self.equipping = false
			self._equipAnim = nil
			if self._introHide then
				self._introHide:Remove()
				self._introHide = nil
			end
		end)

		self._equipTimeConn = RunService.RenderStepped:Connect(function(dt)
			if equip.TimePosition > 0 then
				if self._introHide then
					self._introHide:Remove()
					self._introHide = nil
				end
				
				if self._equipTimeConn then
					self._equipTimeConn:Disconnect()
					self._equipTimeConn = nil
				end
			end
		end)

		local idle = self:LoadAnimation("Idle")
		idle:Play(0)

		for _, bind in self._binds do
			(bind :: Bind):UpdateVisible()
		end
	end
end

function Item.Unequip(self: Class)
	if not self._equipped then
		return
	end

	ParentClass.Unequip(self)

	self.localHeld = false

	if self._equipStopConn then
		self._equipStopConn:Disconnect()
		self._equipStopConn = nil
	end
	
	if self._introHide then
		self._introHide:Remove()
		self._introHide = nil
	end

	if self._equipTimeConn then
		self._equipTimeConn:Disconnect()
		self._equipTimeConn = nil
	end

	self.equipping = false

	for i = #self._anims, 1, -1 do
		local anim = self._anims[i]
		anim:Stop(0)
		table.remove(self._anims, i)
		if self._animDestroyingConns[anim] then
			self._animDestroyingConns[anim]:Disconnect()
			self._animDestroyingConns[anim] = nil
		end
		anim:Destroy()
	end

	self:_clearViewmodel()

	for _, bind in self._binds do
		(bind :: Bind):UpdateVisible()
	end
end

function Item._holderChanged(self: Class, holder: ParentClass.CharacterModel?)
	ParentClass._holderChanged(self, holder)
	
	for id, _ in self._serverAnimConns do
		self:_connectAnim(id)
	end
end

function Item._handleNewHolderPlr(self: Class, plr: Player?)
	ParentClass._handleNewHolderPlr(self, plr)

	if plr ~= Players.LocalPlayer then
		for _, prt in self._model:GetDescendants() do
			if prt:IsA("BasePart") then
				prt.LocalTransparencyModifier = 0
			elseif prt:IsA("ParticleEmitter") and prt:GetAttribute("OriginalTransparency") then
				prt.Transparency = prt:GetAttribute("OriginalTransparency")
			elseif prt:IsA("SurfaceGui") and prt:GetAttribute("OriginalMaxDistance") then
				prt.MaxDistance = prt:GetAttribute("OriginalMaxDistance")
			end
		end
	end
end

function Item.GetViewmodel(self: Class): ViewmodelController.ViewmodelItem?
	return self._viewmodel
end

function Item.ImHolding(self: Class): boolean
	return self._holderPlr:Get() == Players.LocalPlayer
end

function Item.SerializeValues(self: Class)
	local ret = ParentClass.SerializeValues(self)
	ret.Equipped = self._serverEquipped:Get()
	
	return ret
end

function Item._createBind(self: Class, key: Enums.KeyBind, text: string, enabled: boolean?): Bind
	if self._binds[key] then
		error("Bind already exists with key "..key.." on item!")
	end

	local keyBind = KeyBindController:GetKeybind(key)

	local bind = setmetatable({}, Bind) :: Bind
	bind._bind = keyBind
	bind._text = InteractionTextController:AddInteraction(keyBind, text, Enums.InteractionTextPriority.Item)
	bind._item = self
	bind.pressed = EventEmitter.new()
	bind.released = EventEmitter.new()
	bind._enabled = if enabled == nil then true else enabled
	bind._pressConn = keyBind.pressed:Connect(function()
		if not bind._text:IsEnabled() then
			return
		end

		bind.pressed:Fire()
	end)
	bind._releaseConn = keyBind.released:Connect(function()
		if not bind._text:IsEnabled() then
			return
		end

		bind.released:Fire()
	end)

	bind:UpdateVisible()

	self._binds[key] = bind

	return bind
end

function Bind.UpdateVisible(self: Bind)
	self._text:SetEnabled(self._item._equipped and self._item:ImHolding() and self._enabled)
end

function Bind.SetEnabled(self: Bind, enabled: boolean)
	self._enabled = enabled
	self:UpdateVisible()
end

function Bind.SetText(self: Bind, text: string)
	self._text:SetText(text)
end

function Bind.GetItem(self: Bind): Class
	return self._item
end

function Bind.IsEnabled(self: Bind): boolean
	return self._enabled
end

function Item.GetBind(self: Class, key: Enums.KeyBind): Bind?
	return self._binds[key]
end

function Bind.Destroy(self: Bind)
	self._pressConn:Disconnect()
	self._releaseConn:Disconnect()
	self._text:Remove()
	self.pressed:Destroy()
	self.released:Destroy()
end

function Item.Destroy(self: Class)
	ParentClass.Destroy(self)

	self._hideViewmodel:Destroy()
	self._hideConn:Disconnect()
	self.viewmodelChanged:Destroy()
	self._serverEquipped:Destroy()
	self._frameConn:Disconnect()
	self._serverEquipChannged:Disconnect()

	for key, bind in self._binds do
		(bind :: Bind):Destroy()
		self._binds[key] = nil
	end
	
	for id, conn in self._serverAnimConns do
		if conn.Conn then
			conn.Conn:Disconnect()
		end
		self._serverAnimConns[id] = nil
	end
end

return Item