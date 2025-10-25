--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.Item)
local ReplicatedValue = require(ReplicatedStorage.Classes.Util.Net.ReplicatedValue)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Remote = require(ReplicatedStorage.Classes.Util.Net.Remote)
local LockManager = require(ReplicatedStorage.Classes.Util.LockManager)
local ActionContext = require(ReplicatedStorage.Classes.Util.Net.ActionContext)
local Sequence = require(ReplicatedStorage.Classes.Util.Sequence)

-- CONTROLLERS
local InteractionController = require(ReplicatedStorage.Controllers.InteractionController)

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CONSTANTS
local Assets = ReplicatedStorage.Assets

local Item = {}
Item.__index = Item
Item.AnimationsFolder = Assets.Animations.Items.Cup

Item.Config = {
	AnimIntroLength = 0.7,
	AnimOutroLength = 0.55
}

setmetatable(Item, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_full: ReplicatedValue.Class<boolean>,
	_drinkBind: ParentClass.Bind,
	_drinkBttnConn: EventEmitter.Connection,
	_fullConn: EventEmitter.Connection,
	_actionConn: EventEmitter.Connection,
	_liquidHeight: number,
	_drinkAnim: AnimationTrack?
}, Item)) & ParentClass.Class
export type Item = typeof(Item) & ParentClass.Item

function Item.new(model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any}): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Item._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any})
	if serialized.Full == nil then
		error("Full not specified in serialized values in creation of a cup")
	end
	
	ParentClass._init(self, model, uuid, plr, serialized)

	self._full = ReplicatedValue.new(uuid.."_full", serialized.Full)
	self._liquidHeight = 0
	self:SetLiquidHeight(0)
	
	local drinkCtx = self:CreateActionContext("drink",
		function(plr)
			if not self._full then
				return
			end

			if not self._equipped then
				return
			end

			local lock, interactLock, heightUpdate

			return Sequence.new({
				{
					Exec = function()
						lock = self:LockSwapping()
						interactLock = InteractionController:CreateDisable()
						local anim = self:LoadAnimation("Use")
						self._drinkAnim = anim
						anim:Play()

						anim.Stopped:Wait()
					end,
					Cancel = function()

					end,
				}
			}), function(canceled)
				if lock then
					lock:Remove()
				end
				if interactLock then
					interactLock:Remove()
				end
				if self._drinkAnim then
					self._drinkAnim:Stop()
					self._drinkAnim:Destroy()
					self._drinkAnim = nil
				end
				self:SetLiquidHeight(self._full:Get() and 1 or 0)
			end
		end,
		true
	)

	self._drinkBind = self:_createBind(Enums.KeyBind.UseItem, "Drink Coffee", self._full:Get())
	self._drinkBttnConn = self._drinkBind.pressed:Connect(function()
		self:Drink()
	end)
	self._fullConn = self._full.changed:Connect(function()
		self._drinkBind:SetEnabled(self._full:Get() and not drinkCtx:IsActionRunning())
		
		if self._drinkAnim then
			return
		end
		
		if self._full:Get() then
			self:SetLiquidHeight(1)
		else
			self:SetLiquidHeight(0)
		end
	end)
	self._actionConn = drinkCtx.currentActionChanged:Connect(function()
		self._drinkBind:SetEnabled(self._full:Get() and not drinkCtx:IsActionRunning())
	end)
end

function Item.OnFrame(self: Class, dt: number)
	ParentClass.OnFrame(self, dt)
	
	if self._drinkAnim then
		local mainLen = self.Config.AnimOutroLength + self.Config.AnimIntroLength
		if self._drinkAnim.Length < mainLen then
			self:SetLiquidHeight(1)
		else
			self:SetLiquidHeight(1 - math.clamp((self._drinkAnim.TimePosition - self.Config.AnimOutroLength)/(self._drinkAnim.Length-mainLen), 0, 1))
		end
	end
end

function Item._createViewmodel(self: Class)
	local vm = ParentClass._createViewmodel(self)
	
	self:SetLiquidHeight(self:GetLiquidHeight())
	
	return vm
end

function Item.SetLiquidHeight(self: Class, height: number)
	height = math.clamp(height, 0, 1)
	
	if not self._viewmodel then
		self._liquidHeight = height
		return
	end
	
	local model = self._viewmodel :: any
	local ty = model.Handle.Top.Position.Y
	local my = model.Handle.Middle.Position.Y
	local by = model.Handle.Bottom.Position.Y
	local y = (ty - by)*height + by
	if y > my then
		local a = (y - my)/(ty - my)
		model.Liquid.Size = model.Handle.Middle:GetAttribute("Size"):Lerp(model.Handle.Top:GetAttribute("Size"), a)
	else
		local a = (y - by)/(my-by)
		model.Liquid.Size = model.Handle.Bottom:GetAttribute("Size"):Lerp(model.Handle.Middle:GetAttribute("Size"), a)
	end
	
	model.Liquid.Weld.C0 += Vector3.yAxis * (y - model.Liquid.Weld.C0.Position.Y)
	
	self._liquidHeight = height
end

function Item.GetLiquidHeight(self: Class)
	return self._liquidHeight
end

function Item.Drink(self: Class)
	local ctx = self:GetActionContext("drink")
	
	if ctx then
		ctx:DoAction()
	end
end

function Item.GetPickupText(self: Class)
	local baseText = ParentClass.GetPickupText(self)
	if not self._full:Get() then
		return baseText
	end
	return baseText .. ` (Full)`
end

function Item.CanDrop(self: Class)
	local ctx = self:GetActionContext("drink")
	return ParentClass.CanDrop(self) and not self._full:Get() and not (ctx and ctx:IsActionRunning())
end

function Item.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end

	ParentClass.Equip(self)
end

function Item.Unequip(self: Class)
	if not self._equipped then
		return
	end

	ParentClass.Unequip(self)
end

function Item.Destroy(self: Class)
	self._full:Destroy()
	self._fullConn:Disconnect()
	self._actionConn:Disconnect()
	self._drinkBttnConn:Disconnect()
	ParentClass.Destroy(self)
end

function Item.SerializeValues(self: Class)
	local ret = ParentClass.SerializeValues(self)
	ret.Full = self._full:Get()
	return ret
end

return Item