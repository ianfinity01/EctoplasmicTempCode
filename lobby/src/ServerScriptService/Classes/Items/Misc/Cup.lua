--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local ServerScriptService = game:GetService("ServerScriptService")

-- CLASSES
local ParentClass = require(ServerScriptService.Classes.Core.Item)
local ReplicatedValue = require(ReplicatedStorage.Classes.Util.Net.ReplicatedValue)
local GroundItemLimiter = require(ServerScriptService.Classes.Util.GroundItemLimiter)
local Remote = require(ReplicatedStorage.Classes.Util.Net.Remote)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local LockManager = require(ReplicatedStorage.Classes.Util.LockManager)
local ActionContext = require(ReplicatedStorage.Classes.Util.Net.ActionContext)
local Sequence = require(ReplicatedStorage.Classes.Util.Sequence)

-- KNIT SERVICES
local CaffineService = require(ServerScriptService.Services.CaffineService)

-- CONSTANTS
local Assets = ReplicatedStorage.Assets

local Item = {}
Item.GroundCups = {}
Item.__index = Item
Item.AnimationsFolder = Assets.Animations.Items.Cup

setmetatable(Item, ParentClass)

Item.Limiter = GroundItemLimiter.new(25, GroundItemLimiter.DescendantCondition(Item))

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_full: ReplicatedValue.Class<boolean>,
	_fullConn: EventEmitter.Connection,
	_liquidHeight: number
}, Item)) & ParentClass.Class
export type Item = typeof(Item) & ParentClass.Item

function Item.new(model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any}?): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Item.CanDrop(self: Class)
	return ParentClass.CanDrop(self) and not self._full:Get()
end

function Item._init(self: Class, model: ParentClass.ItemModel, uuid: string, plr: Player?, serialized: {[string]: any}?)	
	ParentClass._init(self, model, uuid, plr, serialized)
	
	self._full = ReplicatedValue.new(uuid.."_full", serialized and serialized.Full or false)
	self._liquidHeight = 0 
	
	self:SetLiquidHeight(0)
	
	local drinkCtx = self:CreateActionContext("drink", function(plr)
		if not self._full:Get() then
			return
		end

		if not self._equipped then
			return
		end

		local lock
		local anim

		return Sequence.new({
			{
				Exec = function()
					lock = self:LockSwapping()
					anim = self:LoadAnimation("Use")
					anim:Play()
					
					self._full:Set(false)

					repeat task.wait() until anim.Length > 0
					
					task.wait(anim.Length/2)
					self:SetLiquidHeight(0)
					
					if anim.IsPlaying then
						anim.Stopped:Wait()
					end
				end,
				Cancel = function()

				end,
			}
		}), function(canceled)
			if lock then
				lock:Remove()
			end
			if anim then
				anim:Stop()
				anim:Destroy()
			end
			if canceled then
				self._full:Set(true)
			else
				CaffineService:IncreaseCaffination(plr)
			end
			self:SetLiquidHeight(self._full:Get() and 1 or 0)
		end
	end, true)
	
	self._fullConn = self._full.changed:Connect(function()
		if drinkCtx:IsActionRunning() then
			return
		end
		
		self:SetLiquidHeight(self._full:Get() and 1 or 0)
	end)
end

function Item.SetLiquidHeight(self: Class, height: number)
	height = math.clamp(height, 0, 1)

	local model = self._model :: any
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

function Item._handleNewHolderPlr(self: Class, newPlr: Player?)
	if not newPlr and self._full and self._full:Get() then
		self:Destroy()
		self._model:Destroy()
		return
	end

	ParentClass._handleNewHolderPlr(self, newPlr)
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

function Item.Fill(self: Class)
	self._full:Set(true)
end

function Item.Empty(self: Class)
	self._full:Set(false)
end

function Item.IsFull(self: Class): boolean
	return self._full:Get()
end

function Item.SerializeValues(self: Class)
	local ret = ParentClass.SerializeValues(self)
	ret.Full = self._full:Get()
	return ret
end

function Item.Destroy(self: Class)	
	self._fullConn:Disconnect()	
	self._full:Destroy()
	ParentClass.Destroy(self)
end

function Item.Unequip(self: Class)
	if not self._equipped then
		return
	end

	ParentClass.Unequip(self)
end

return Item