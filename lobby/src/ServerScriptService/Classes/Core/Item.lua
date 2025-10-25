--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local HTTPService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

-- CLASSES
local ParentClass = require(ReplicatedStorage.Classes.Core.ItemBase)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local ReplicatedValue = require(ReplicatedStorage.Classes.Util.Net.ReplicatedValue)
local LockManager = require(ReplicatedStorage.Classes.Util.LockManagerLite)

local Item = {}
Item.__index = Item

setmetatable(Item, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_activeJoints: {JointInstance},
	_anims: {AnimationTrack},
	_animDestroyingConns: {[AnimationTrack] : RBXScriptConnection},
	equipping: boolean,
	_equipConn: RBXScriptConnection?,
	_descendantConn: RBXScriptConnection,
	_pickupBlocker: LockManager.Class,
	_equipRep: ReplicatedValue.Class<boolean>,
	_equipAnim: AnimationTrack?
}, Item)) & ParentClass.Class
export type ItemModel = ParentClass.ItemModel
export type Item = typeof(Item) & ParentClass.ItemBase

function Item.new(model: ParentClass.ItemModel, uuid: string, holderPlr: Player?, data: {[string]: any}?): Class
	error("Please create items with the new ReplicatedStorage/Modules/ItemManager module!")
end

function Item._init(self: Class, model: ParentClass.ItemModel, uuid: string, holderPlr: Player?, data: {[string]: any}?)
	self._anims = {}
	self._animDestroyingConns = {}
	self._activeJoints = {}
	self.equipping = false
	
	ParentClass._init(self, model, uuid, holderPlr)
	
	self._pickupBlocker = LockManager.new()
	self._equipRep = ReplicatedValue.new(uuid.."_serverEquipped", data and data.Equipped or false)
	
	for _, desc in model:GetDescendants() do
		self:_handleDescendant(desc)
	end
	self._descendantConn = model.DescendantAdded:Connect(function(desc)
		self:_handleDescendant(desc)
	end)
end

function Item.SerializeValues(self: Class)
	local ret = ParentClass.SerializeValues(self)
	ret.Equipped = self._equipRep:Get()

	return ret
end

function Item.CanPickup(self: Class): boolean
	return not self._pickupBlocker:Get()
end

function Item.LockPickup(self: Class): LockManager.Lock
	return self._pickupBlocker:AddLock()
end

function Item._handleDescendant(self: Class, desc: Instance)
	if desc:IsA("BasePart") then
		desc.CollisionGroup = self:GetCollisionGroup()
	end
end

function Item.GetCollisionGroup(self: Class): string
	return self:IsHeld() and "PlayerInner" or "Interact"
end

function Item._createJoints(self: Class)
	if not self._holder then
		return
	end
	
	for _, desc in self._model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = false
		end
	end
	
	for _, joint in self._model.Joints:GetChildren() do
		if not joint:IsA("JointInstance") then
			continue
		end
		
		local target = self._holder:FindFirstChild(joint.Name)
		
		if not target or not target:IsA("BasePart") then
			continue
		end
		
		joint.Part0 = target
		table.insert(self._activeJoints, joint)
	end
end

function Item._disconnectJoints(self: Class)
	for i = #self._activeJoints, 1, -1 do
		local joint = self._activeJoints[i]
		joint.Part0 = nil
		table.remove(self._activeJoints, i)
	end
end

function Item.LoadAnimation(self: Class, name: string): AnimationTrack
	local thirdFolder = self.AnimationsFolder:FindFirstChild("Third")
	local anim = thirdFolder and thirdFolder:FindFirstChild(name) or Item.AnimationsFolder.Third:FindFirstChild(name)

	if not anim then
		error("Invalid animation name, "..anim)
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

	if not self._holder then
		error("Cannot load a third person animation if there is no holder!")
	end

	local track = self._holder.Humanoid.Animator:LoadAnimation(anim)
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

function Item.Equip(self: Class)
	if not self._holder then
		return
	end

	if self._equipped then
		return
	end
	
	self._equipRep:Set(true)
	self.equipping = true
	local equip = self:LoadAnimation("Equip")
	equip:Play(0)
	self._equipAnim = equip
	self._equipConn = equip.Ended:Once(function()
		self.equipping = false
		self._equipConn = nil
		self._equipAnim = nil
	end)
	
	local idle = self:LoadAnimation("Idle")
	idle:Play(0)
	
	self._model.Parent = self._holder
	ParentClass.Equip(self)

	self:_createJoints()
end

function Item.Unequip(self: Class)
	if not self._equipped then
		return
	end
	
	self._equipRep:Set(false)
	
	self.equipping = false
	if self._equipConn then
		self._equipConn:Disconnect()
		self._equipConn = nil
	end
	
	for i = #self._anims, 1, -1 do
		local anim = self._anims[i]
		--print(anim.Animation.Name)
		anim:Stop(0)
		table.remove(self._anims, i)
		if self._animDestroyingConns[anim] then
			self._animDestroyingConns[anim]:Disconnect()
			self._animDestroyingConns[anim] = nil
		end
		anim:Destroy()
	end
	
	local holderPlr = self._holderPlr:Get()
	if holderPlr then
		self._model.Parent = holderPlr:WaitForChild("Backpack")
	else
		self._model.Parent = game.Workspace.GroundItems
	end
	ParentClass.Unequip(self)

	self:_disconnectJoints()
end

function Item._handleNewHolderPlr(self: Class, newPlr: Player?)
	ParentClass._handleNewHolderPlr(self, newPlr)
	
	if newPlr then
		self._model.Parent = newPlr:WaitForChild("Inventory")
		self._model:RemoveTag("ItemPickup")
	else
		self._model.Parent = game.Workspace.GroundItems
		self._model:AddTag("ItemPickup")
	end
	
	for _, desc in self._model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.CollisionGroup = self:GetCollisionGroup()
		end
	end
end

function Item._setHolder(self: Class, plr: Player?)
	self._holderPlr:Set(plr)
end

function Item.Destroy(self: Class)	
	self._descendantConn:Disconnect()
	self._equipRep:Destroy()
	
	ParentClass.Destroy(self)
end

return Item