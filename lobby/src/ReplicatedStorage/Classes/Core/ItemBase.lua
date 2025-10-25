--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local HTTPService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ReplicatedValue = require(ReplicatedStorage.Classes.Util.Net.ReplicatedValue)
local ReplicatedLockManager = require(ReplicatedStorage.Classes.Util.Net.ReplicatedLockManager)
local ActionContext = require(ReplicatedStorage.Classes.Util.Net.ActionContext)
local Sequence = require(ReplicatedStorage.Classes.Util.Sequence)

-- CONSTANTS
local Assets = ReplicatedStorage.Assets

local Item = {}
Item.__index = Item
Item.ItemDestroyed = EventEmitter.new() :: EventEmitter.Class<Class>
Item.AnimationsFolder = Assets.Animations.Items.Default

setmetatable(Item, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_uuid: string,
	_holder: CharacterModel?,
	_holderPlr: ReplicatedValue.Class<Player?>,
	_model: ItemModel,
	_primaryPart: BasePart,
	holderChanged: EventEmitter.Class<CharacterModel?>,
	_touchConns: {[BasePart]: RBXScriptConnection},
	_conns: {RBXScriptConnection|EventEmitter.Connection},
	_characterConns: {RBXScriptConnection},
	_equipped: boolean,
	_allowSwapping: ReplicatedLockManager.Class,
	_actionCtxs: {[string]: {CTX: ActionContext.Class, cancelSwap: boolean}},
}, Item)) & ParentClass.Class
export type ItemBase = typeof(Item)

export type ItemModel = Model & {
	Joints: Folder
}

export type CharacterModel = Model & {
	Humanoid: Humanoid & {
		Animator: Animator
	}
}

function Item.new(model: ItemModel, uuid: string, holderPlr: Player?, serializedValues: {[string]: any}?): Class
	error(`Attempt to instantiate abstract class {script.Name}.`)
end

function Item._init(self: Class, model: ItemModel, uuid: string, holderPlr: Player?, serializedValues: {[string]: any}?)
	ParentClass._init(self)

	self._equipped = false
	self._uuid = uuid
	self._model = model
	self._primaryPart = model.PrimaryPart :: BasePart or model:FindFirstChild("Handle") :: BasePart
	self._holderPlr = ReplicatedValue.new(uuid.."_holderPlr", holderPlr)
	self._holder = holderPlr and (holderPlr.Character :: CharacterModel)
	self._touchConns = {}
	self._conns = {}
	self._characterConns = {}
	self._actionCtxs = {}
	self.holderChanged = EventEmitter.new()
	self._allowSwapping = ReplicatedLockManager.new(uuid.."_locked", if RunService:IsClient() and serializedValues then not not serializedValues._locked else nil)

	self:_loadSerialization(serializedValues or {})

	for _, prt in self._model:GetDescendants() do
		self:_setupTouchConn(prt)
	end

	table.insert(self._conns, self._model.DescendantAdded:Connect(function(prt)
		self:_setupTouchConn(prt)
	end))
	table.insert(self._conns, self._model.DescendantRemoving:Connect(function(prt)
		if not prt:IsA("BasePart") then
			return
		end

		local conn = self._touchConns[prt]
		if conn then
			conn:Disconnect()
			self._touchConns[prt] = nil
		end
	end))
	table.insert(self._conns, self._holderPlr.changed:Connect(function(plr: Player?)
		self:_handleNewHolderPlr(plr)
	end))
	self:_handleNewHolderPlr(holderPlr)
	table.insert(self._conns, (RunService:IsServer() and RunService.Heartbeat or RunService.RenderStepped):Connect(function(deltaTime)
		self:Frame(deltaTime)
	end))
	table.insert(self._conns, self.holderChanged:Connect(function(newHolder: CharacterModel?)
		self:_holderChanged(newHolder)
	end))
	self:_holderChanged(self._holder)
end

function Item.CanDrop(self: Class): boolean
	return true
end

function Item._loadSerialization(self: Class, serialization: {[string]: any})

end

function Item.LockSwapping(self: Class): ReplicatedLockManager.Lock
	return self._allowSwapping:AddLock()
end

function Item.GetPrimaryPart(self: Class): BasePart
	return self._primaryPart
end

function Item.GetModel(self: Class): ItemModel
	return self._model
end

function Item.GetUUID(self: Class): string
	return self._uuid
end

function Item.CreateActionContext(self: Class, name: string, sequenceMaker: (Player, ...any)->(Sequence.Class?, (boolean)->()?), cancelOnSwap: boolean): ActionContext.Class
	if self._actionCtxs[name] then
		error("There is already an ActionContext with name "..name.." on this item!")
	end
	
	local ctx = ActionContext.new("ctx_"..self._uuid.."_"..name, function(plr)
		return plr == self._holderPlr:Get()
	end, sequenceMaker)
	
	self._actionCtxs[name] = {
		CTX = ctx,
		cancelSwap = cancelOnSwap
	}
	
	return ctx
end

function Item.GetActionContext(self: Class, name: string): ActionContext.Class?
	return self._actionCtxs[name] and self._actionCtxs[name].CTX
end

function Item.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end
	self._equipped = true
end

function Item.Unequip(self: Class)
	if not self._equipped then
		return
	end
	
	for _, ctx in self._actionCtxs do
		if ctx.cancelSwap then
			(ctx.CTX :: ActionContext.Class):CancelAll()
		end
	end
	
	self._equipped = false
end

function Item._holderChanged(self: Class, holder: CharacterModel?)
	--if not holder then
	--	self:Unequip()
	--end
end

function Item._handleNewHolderPlr(self: Class, plr: Player?)
	self:_clearCharacterConns()
	for _, ctx in self._actionCtxs do
		(ctx.CTX :: ActionContext.Class):CancelAll()
	end
	if not plr then
		if self._holder then
			self._holder = nil
			self.holderChanged:Fire(nil)
		end
		return
	end
	if self._holder :: Model? ~= plr.Character then
		self._holder = plr.Character :: CharacterModel
		self.holderChanged:Fire(self._holder)
	end
	table.insert(self._characterConns, plr.CharacterAdded:Connect(function(chr)
		if chr == self._holder :: Model? then
			return
		end
		self._holder = chr :: CharacterModel
		self.holderChanged:Fire(self._holder)
	end))
	table.insert(self._characterConns, plr.CharacterRemoving:Connect(function(chr)
		if self._holder == nil then
			return
		end
		self._holder = nil
		self.holderChanged:Fire(self._holder)
	end))
end

function Item._setupTouchConn(self: Class, prt: Instance)
	if not prt:IsA("BasePart") then
		return
	end

	self._touchConns[prt] = prt.Touched:Connect(function(otherPrt: BasePart)
		self:Touched(otherPrt, prt)
	end)
end

function Item.Frame(self: Class, deltaTime: number)

end

function Item.Touched(self: Class, otherPart: BasePart, myPart: BasePart)

end

function Item.IsHeld(self: Class): boolean
	return not not self._holderPlr:Get()
end

function Item.GetHolderPlayer(self: Class): Player?
	return self._holderPlr:Get()
end

function Item._clearCharacterConns(self: Class)
	while #self._characterConns > 0 do
		local conn = self._characterConns[#self._characterConns]
		table.remove(self._characterConns, #self._characterConns)
		conn:Disconnect()
	end
end

function Item.Destroy(self: Class)
	self:Unequip()

	self.holderChanged:Destroy()

	while #self._conns > 0 do
		local conn = self._conns[#self._conns]
		table.remove(self._conns, #self._conns);
		(conn :: RBXScriptConnection):Disconnect()
	end
	self:_clearCharacterConns()
	for prt, conn in self._touchConns do
		conn:Disconnect()
		self._touchConns[prt] = nil
	end
	
	for name, ctx in self._actionCtxs do
		(ctx.CTX :: ActionContext.Class):Destroy()
	end
	

	self._allowSwapping:Destroy()

	Item.ItemDestroyed:Fire(self)
end

function Item.SerializeValues(self: Class) : {[string]: any}
	return {
		_locked = self._allowSwapping:IsLocked()
	}
end

return Item