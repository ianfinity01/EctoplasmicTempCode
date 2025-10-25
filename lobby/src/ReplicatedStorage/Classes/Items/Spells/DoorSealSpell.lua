--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService("RunService")

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.Item)
local Remote = require(ReplicatedStorage.Classes.Util.Net.Remote)
local Sequence = require(ReplicatedStorage.Classes.Util.Sequence)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Inventory = require(ReplicatedStorage.Classes.Core.Inventory)

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- COMPONENTS
local SpellRing = require(ReplicatedStorage.ClientComponents.VFX.SpellRing)

-- CONTROLLERS
local ComponentController = require(ReplicatedStorage.Controllers.ClientComponentController)

-- CONSTANTS
local Assets = ReplicatedStorage.Assets

local Item = {}
Item.__index = Item
Item.AnimationsFolder = Assets.Animations.Items.DoorSealSpell

setmetatable(Item, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_centerSpellRing: SpellRing.Class,
	_handSpellRings: {SpellRing.Class},
	_model: ParentClass.ItemModel & {
		Left: Model,
		Right: Model
	},
	_viewmodelCenter: SpellRing.Class?,
	_viewmodelSpellRings: {SpellRing.Class},
	_castBind: ParentClass.Bind,
	_castConn: EventEmitter.Connection,
	_actionConn: EventEmitter.Connection
}, Item)) & ParentClass.Class
export type Item = typeof(Item) & ParentClass.Item

function Item.new(model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any}): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Item._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any})
	ParentClass._init(self, model, uuid, plr, serialized)
	
	self._centerSpellRing = ComponentController:GetInstanceComponentByTag(self._model, "SpellRing") :: SpellRing.Class
	self._handSpellRings = {
		ComponentController:GetInstanceComponentByTag(self._model.Left, "SpellRing") :: SpellRing.Class,
		ComponentController:GetInstanceComponentByTag(self._model.Right, "SpellRing") :: SpellRing.Class
	}
	
	self._centerSpellRing:Hide()
	
	for _, ring in self._handSpellRings do
		(ring :: SpellRing.Class):Hide()
	end

	self:ConnectServerAnimPlay(self.AnimationsFolder.Third.Equip.AnimationId, function(track: AnimationTrack)
		local showConn = track:GetMarkerReachedSignal("Show"):Once(function(len)
			len = tonumber(len) or 0
			for _, ring in self._handSpellRings do
				(ring :: SpellRing.Class):DoIntro(len)
			end
		end)
		track.Stopped:Once(function()
			showConn:Disconnect()
		end)
	end)
	
	self:ConnectServerAnimPlay(self.AnimationsFolder.Third.Use.AnimationId, function(track: AnimationTrack)
		for _, ring in self._handSpellRings do
			(ring :: SpellRing.Class):Show()
		end
		
		local inConn, outConn
		local c1 = track:GetMarkerReachedSignal("FadeIn"):Once(function(len)
			len = tonumber(len) or 0
			
			local start = tick()
			inConn = RunService.RenderStepped:Connect(function(dt)
				if tick() >= start + len then
					if self._centerSpellRing then
						self._centerSpellRing:Show()
					end
					for _, ring in self._handSpellRings do
						(ring :: SpellRing.Class):Hide()
					end
					inConn:Disconnect()
					return
				end

				local t = (tick()-start)/len
				for _, ring in self._handSpellRings do
					(ring :: SpellRing.Class):SetTransparency(t)
				end
				if self._centerSpellRing then
					self._centerSpellRing:SetTransparency(1-t)
				end
			end)
		end)
		local c2 = track:GetMarkerReachedSignal("FadeOut"):Once(function(len)
			len = tonumber(len) or 0
			local start = tick()
			outConn = RunService.RenderStepped:Connect(function(dt)
				if tick() >= start + len then
					if self._centerSpellRing then
						self._centerSpellRing:Hide()
					end
					outConn:Disconnect()
					return
				end

				local t = (tick()-start)/len
				if self._centerSpellRing then
					self._centerSpellRing:SetTransparency(t)
				end
			end)
		end)
		track.Stopped:Once(function()
			c1:Disconnect()
			c2:Disconnect()
			if inConn then
				inConn:Disconnect()
			end
			if outConn then
				outConn:Disconnect()
			end
		end)
	end)
	
	if self._equipped then
		for _, ring in self._handSpellRings do
			(ring :: SpellRing.Class):Show()
		end
		self._centerSpellRing:Hide()
	end
	
	local castCtx = self:CreateActionContext("cast",
		function(plr)			
			local inConn, outConn, swapLock, finishHide
			
			return Sequence.new({
				{
					Exec = function()
						swapLock = self:LockSwapping()
						
						local anim = self:LoadAnimation("Use")
						anim:Play()
						
						anim:GetMarkerReachedSignal("FadeIn"):Once(function(len)
							len = tonumber(len) or 0
							local start = tick()
							inConn = RunService.RenderStepped:Connect(function(dt)
								if tick() >= start + len then
									if self._viewmodelCenter then
										self._viewmodelCenter:Show()
									end
									for _, ring in self._viewmodelSpellRings do
										(ring :: SpellRing.Class):Hide()
									end
									inConn:Disconnect()
									return
								end
								
								local t = (tick()-start)/len
								for _, ring in self._viewmodelSpellRings do
									(ring :: SpellRing.Class):SetTransparency(t)
								end
								if self._viewmodelCenter then
									self._viewmodelCenter:SetTransparency(1-t)
								end
							end)
						end)
						
						anim:GetMarkerReachedSignal("FadeOut"):Once(function(len)
							len = tonumber(len) or 0
							local start = tick()
							outConn = RunService.RenderStepped:Connect(function(dt)
								if tick() >= start + len then
									if self._viewmodelCenter then
										self._viewmodelCenter:Hide()
									end
									outConn:Disconnect()
									return
								end
								
								local t = (tick()-start)/len
								if self._viewmodelCenter then
									self._viewmodelCenter:SetTransparency(t)
								end
							end)
						end)
						
						anim:GetMarkerReachedSignal("END"):Wait()
						
						finishHide = self._hideViewmodel:AddLock()
					end,
					Cancel = function()

					end,
				}
			}), function(canceled)
				if swapLock then
					swapLock:Remove()
				end
				if inConn then
					inConn:Disconnect()
				end
				if outConn then
					outConn:Disconnect()
				end
				if finishHide then
					finishHide:Remove()
				end
				
				if self._viewmodelCenter then
					self._viewmodelCenter:Hide()
				end
				for _, ring in self._viewmodelSpellRings do
					(ring :: SpellRing.Class):SetTransparency(0)
				end

				if not canceled then
					local inventory = Inventory.GetExistingPlayerInventory(plr)
					if inventory then
						inventory:SetOverride(0)
					end
				end
			end
		end,
		true
	)

	self._castBind = self:_createBind(Enums.KeyBind.UseItem, "Cast", true)
	self._castConn = self._castBind.pressed:Connect(function()
		if self._equipAnim then
			return
		end
		
		castCtx:DoAction()
	end)
	self._actionConn = castCtx.currentActionChanged:Connect(function()
		self._castBind:SetEnabled(not castCtx:IsActionRunning())
	end)
end

function Item.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end

	ParentClass.Equip(self)
	
	for _, ring in self._handSpellRings do
		(ring :: SpellRing.Class):Hide()
	end
	self._centerSpellRing:Hide()
	
	if self:ImHolding() and self._viewmodelCenter then
		self._viewmodelCenter:Hide()
		
		if self._equipAnim then
			for _, ring in self._viewmodelSpellRings do
				(ring :: SpellRing.Class):Hide()
			end
			
			self._equipAnim:GetMarkerReachedSignal("Show"):Connect(function(param)
				local len = tonumber(param) or 0
				for _, ring in self._viewmodelSpellRings do
					(ring :: SpellRing.Class):DoIntro(len)
				end
			end)
		else
			for _, ring in self._viewmodelSpellRings do
				(ring :: SpellRing.Class):Show()
			end
		end
	end
end

function Item.OnFrame(self: Class, dt: number)
	ParentClass.OnFrame(self, dt)
	
	if self._viewmodel and self._viewmodelCenter then
		local scale = self._viewmodelCenter:CalculateScaleFromControl((self._viewmodel :: any).ScaleCtrl.Position)
		self._viewmodelCenter:SetScale(scale)
	end
	
	local scale = self._centerSpellRing:CalculateScaleFromControl((self._model :: any).ScaleCtrl.Position)
	self._centerSpellRing:SetScale(scale)
end

function Item._createViewmodel(self: Class)
	local viewmodel = ParentClass._createViewmodel(self)
	
	self._viewmodelCenter = ComponentController:GetInstanceComponentByTag(viewmodel, "SpellRing") :: SpellRing.Class
	self._viewmodelSpellRings = {
		ComponentController:GetInstanceComponentByTag((viewmodel :: any).Left, "SpellRing") :: SpellRing.Class,
		ComponentController:GetInstanceComponentByTag((viewmodel :: any).Right, "SpellRing") :: SpellRing.Class
	}
	
	return viewmodel
end

function Item._clearViewmodel(self: Class)
	ParentClass._clearViewmodel(self)
	
	self._viewmodelCenter = nil
	self._viewmodelSpellRings = {}
end

function Item.Unequip(self: Class)
	if not self._equipped then
		return
	end

	ParentClass.Unequip(self)
end

function Item.Destroy(self: Class)
	ParentClass.Destroy(self)
	
	self._castConn:Disconnect()
	self._actionConn:Disconnect()
end

return Item