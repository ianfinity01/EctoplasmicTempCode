--!strict
-- SERVICES
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local HTTPService = game:GetService("HttpService")

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)
local Remote = require(ReplicatedStorage.Classes.Util.Net.Remote)
local Sequence = require(ReplicatedStorage.Classes.Util.Sequence)

-- MODULES
local Enums = require(ReplicatedStorage.Enums)

-- CONSTANTS
local TESTING_MODE = false

local ActionContext = {}
ActionContext.__index = ActionContext

setmetatable(ActionContext, ParentClass)

local Action = {}
Action.__index = Action

setmetatable(Action, ParentClass)

-- TYPE DEF
export type Class = typeof(setmetatable({}::{
	_uuid: string,
	_remote: Remote.Class,
	_remoteConn: EventEmitter.Connection,
	_playerCondition: (Player)->(boolean),
	_sequenceGetter: (plr: Player, ...any)->(Sequence.Class?, (boolean)->()?),
	_currentAction: Action?,
	currentActionChanged: EventEmitter.Class<Action?>
}, ActionContext)) & ParentClass.Class
export type Action = typeof(setmetatable({}::{
	_ctx: Class,
	_seq: Sequence.Class,
	_onEnd: (boolean) -> ()?,
	_player: Player,
	_uuid: string,
	_stopConn: EventEmitter.Connection,
	_localRunning: boolean,
	_otherRunning: boolean,
	_ended: boolean
}, Action)) & ParentClass.Class

function ActionContext.new(uuid: string, playerCondition: (Player)->(boolean), sequenceGetter: (plr: Player, ...any)->(Sequence.Class?, (boolean)->()?)): Class
	local self = setmetatable({}, ActionContext) :: Class
	self:_init(uuid, playerCondition, sequenceGetter)

	return self
end

function ActionContext._init(self: Class, uuid: string, playerCondition: (Player)->(boolean), sequenceGetter: (plr: Player, ...any)->(Sequence.Class?, (boolean)->()?))
	self._uuid = uuid
	self._playerCondition = playerCondition
	self._sequenceGetter = sequenceGetter
	self.currentActionChanged = EventEmitter.new()
	
	ParentClass._init(self)
	
	self._remote = Remote.new(uuid)
	if RunService:IsClient() then
		self._remoteConn = self._remote.triggered:Connect(function(msgType: Enums.ActionContextRemoteType, uuid: string, ...)
			if msgType == Enums.ActionContextRemoteType.New then
				if self._currentAction then
					self._remote:Fire(Enums.ActionContextRemoteType.Cancel, uuid)
					return
				end
				
				local seq, onEnd = self._sequenceGetter(Players.LocalPlayer, ...)

				if not seq then
					self._remote:Fire(Enums.ActionContextRemoteType.Cancel, uuid)
					return
				end
				
				self:_createAction(Players.LocalPlayer, uuid, seq, onEnd)
			elseif msgType == Enums.ActionContextRemoteType.Cancel then
				if not self._currentAction or self._currentAction._uuid ~= uuid then
					return
				end
				
				self._currentAction:_otherCanceled(...)
			elseif msgType == Enums.ActionContextRemoteType.End then
				if not self._currentAction or self._currentAction._uuid ~= uuid then
					return
				end

				self._currentAction:_otherEnded()
			end
		end)
	else
		self._remoteConn = self._remote.triggered:Connect(function(plr: Player, msgType: Enums.ActionContextRemoteType, uuid: string, ...)			
			if msgType == Enums.ActionContextRemoteType.New then
				if not self._playerCondition(plr) then
					return
				end
				
				if self._currentAction then
					self._remote:Fire(plr, Enums.ActionContextRemoteType.Cancel, uuid)
					return
				end
				
				local seq, onEnd = self._sequenceGetter(plr, ...)
				
				if not seq then
					self._remote:Fire(plr, Enums.ActionContextRemoteType.Cancel, uuid)
					return
				end
				
				self:_createAction(plr, uuid, seq, onEnd)
			elseif msgType == Enums.ActionContextRemoteType.Cancel then
				if not self._currentAction or self._currentAction._uuid ~= uuid or self._currentAction._player ~= plr then
					return
				end

				self._currentAction:_otherCanceled(...)
			elseif msgType == Enums.ActionContextRemoteType.End then
				if not self._currentAction or self._currentAction._uuid ~= uuid or self._currentAction._player ~= plr then
					return
				end

				self._currentAction:_otherEnded()
			end
		end)
	end
end

function ActionContext.CancelAll(self: Class, ...)
	if self._currentAction then
		self._currentAction:Cancel(...)
	end
end

function ActionContext.GetCurrentAction(self: Class): Action?
	return self._currentAction
end

function ActionContext.DoAction(self: Class, ...): Action?
	if not RunService:IsClient() then
		error("DoAction must be run on the client, if on server use MakePlayerDoAction.")
	end
	
	if not self._playerCondition(Players.LocalPlayer) then
		return
	end
	
	local seq, onEnd = self._sequenceGetter(Players.LocalPlayer, ...)
	
	if not seq then
		return
	end
	
	local action = self:_createAction(Players.LocalPlayer, HTTPService:GenerateGUID(false), seq, onEnd)
	
	self._remote:Fire(Enums.ActionContextRemoteType.New, action._uuid, ...)
	
	return action
end

function ActionContext.MakePlayerDoAction(self: Class, plr: Player, ...): Action?
	if not RunService:IsServer() then
		error("MakePlayerDoAction must be run on the server, if on client use DoAction.")
	end
	
	local seq, onEnd = self._sequenceGetter(plr, ...)
	
	if not seq then
		return
	end
	
	local action = self:_createAction(plr, HTTPService:GenerateGUID(false), seq, onEnd)
	
	self._remote:Fire(plr, Enums.ActionContextRemoteType.New, action._uuid, ...)
	
	return action
end

function ActionContext._createAction(self: Class, plr: Player, uuid: string, seq: Sequence.Class, onEnd: (boolean)->()?): Action
	if self._currentAction then
		error("An action is already being performed!")
	end

	local action = setmetatable({}, Action) :: Action
	action:_init(plr, self, uuid, seq, onEnd)

	self._currentAction = action
	
	self.currentActionChanged:Fire()
	
	return action
end

function ActionContext.IsActionRunning(self: Class): boolean
	return not not self._currentAction
end

function ActionContext.Destroy(self: Class, ...)
	self._remote:Destroy()
	self._remoteConn:Disconnect()
	self.currentActionChanged:Destroy()
	
	if self._currentAction then
		self._currentAction:Cancel(...)
	end
end

function Action._testPrint(self: Action, msg: string)
	if TESTING_MODE then
		print(self._uuid..": "..msg)
	end
end

function Action._init(self: Action, player: Player, ctx: Class, uuid: string, seq: Sequence.Class, onEnd: (boolean)->()?)
	self._ctx = ctx
	self._seq = seq
	self._player = player
	self._uuid = uuid
	self._onEnd = onEnd
	self._localRunning = true
	self._otherRunning = true
	self._ended = false
	
	self:_testPrint("Start")
	
	self._stopConn = self._seq.stopped:Connect(function(canceled, ...)
		self:_testPrint(canceled and "Local Canceled" or "Local Ended")
		if self._ended then
			return
		end
		
		self._localRunning = false
		if (RunService:IsClient()) then
			self._ctx._remote:Fire(
				canceled and Enums.ActionContextRemoteType.Cancel or Enums.ActionContextRemoteType.End,
				self._uuid,
				...
			)
		else
			self._ctx._remote:Fire(
				self._player,
				canceled and Enums.ActionContextRemoteType.Cancel or Enums.ActionContextRemoteType.End,
				self._uuid,
				...
			)
		end
		
		if canceled then
			self._otherRunning = false
		end
		if not self._otherRunning then
			self:_runOnEnd(canceled)
			self:_destroy()
		end
	end)
	
	self._seq:Run()
end

function Action.Destroy(self: Action, ...)
	self:_testPrint("Destroyed")
	if self._ended then
		return
	end
	
	if self._localRunning then
		self:Cancel(...)
	elseif self._otherRunning then
		if (RunService:IsClient()) then
			self._ctx._remote:Fire(
				Enums.ActionContextRemoteType.Cancel,
				self._uuid,
				...
			)
		else
			self._ctx._remote:Fire(
				self._player,
				Enums.ActionContextRemoteType.Cancel,
				self._uuid,
				...
			)
		end
		self._otherRunning = false
		
		self:_runOnEnd(true)

		self:_destroy()
	end
end

function Action._runOnEnd(self: Action, canceled: boolean)
	self:_testPrint("On End")
	if self._onEnd then
		task.spawn(function()
			self._onEnd(canceled)
		end)
	end
end

function Action._destroy(self: Action)
	self:_testPrint("Destroyed")
	self._ended = true
	self._localRunning = false
	self._stopConn:Disconnect()
	
	if self._ctx._currentAction == self then
		self._ctx._currentAction = nil
		self._ctx.currentActionChanged:Fire()
	end
end

function Action._otherCanceled(self: Action, ...)
	self:_testPrint("Other Cancel")
	
	if self._ended then
		return
	end
	
	self._otherRunning = false
	if self._localRunning then
		self._stopConn:Disconnect()
		self._seq:Cancel(...)
		self._localRunning = false
	else
		self._seq:_runCancelCallback(...)
	end
	
	self:_runOnEnd(true)
	
	self:_destroy()
end

function Action._otherEnded(self: Action)
	self:_testPrint("Other End")
	
	if self._ended then
		return
	end
	
	self._otherRunning = false
	if not self._localRunning then
		self:_runOnEnd(false)
		self:_destroy()
	end
end

function Action.Cancel(self: Action, ...)
	self:_testPrint("Cancel Called")
	
	if self._ended then
		return
	end
	
	if not self._localRunning then
		self._seq:_runCancelCallback(...)
		
		if (RunService:IsClient()) then
			self._ctx._remote:Fire(
				Enums.ActionContextRemoteType.Cancel,
				self._uuid,
				...
			)
		else
			self._ctx._remote:Fire(
				self._player,
				Enums.ActionContextRemoteType.Cancel,
				self._uuid,
				...
			)
		end
		self._otherRunning = false
		
		self:_runOnEnd(true)
		self:_destroy()	
		return
	end
	self._seq:Cancel(...)
end

return ActionContext