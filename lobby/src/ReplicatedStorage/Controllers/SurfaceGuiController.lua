--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)
local Places = require(ReplicatedStorage.Data.Places)

-- CLASSES
local EventEmitter = require(ReplicatedStorage.Classes.Util.EventEmitter)

-- CONSTANTS
local player = Players.LocalPlayer
local playerGui = player.PlayerGui
local mouse = player:GetMouse()

-- INITIALIZATION

-- CONTROLLER DEF
local SurfaceGuiController = {
	Name = "SurfaceGuiController",
	Guis =
		(if game.PlaceId == Places.Appartment then {
			playerGui:WaitForChild("Phone"),
			playerGui:WaitForChild("Laptop"),
			playerGui:WaitForChild("Guests")
		
	} else {}) :: {SurfaceGui},
	HoverTarget = nil :: GuiObject?,
	HoverTargetInteractable = nil :: boolean?,
	HoverTargetChanged = EventEmitter.new() :: EventEmitter.Class<GuiObject?, GuiObject?>,
	Clicked = EventEmitter.new() :: EventEmitter.Class<GuiObject?>,
	ButtonDown = EventEmitter.new() :: EventEmitter.Class<GuiObject?>,
	ButtonUp = EventEmitter.new() :: EventEmitter.Class<GuiObject?>,
	_targetData = nil :: TargetData?,
	_clickTarget = nil :: GuiObject?,
	_guiClickConns = {},
	_guiDestroyConns = {},
	_overrides = (if game.PlaceId == Places.Appartment then {
		ReplicatedStorage.LaptopCode,
		ReplicatedStorage.Controllers.MatchSelectionController,
		ReplicatedStorage.Controllers.GuestsController
	} else {}) :: {Instance},
	MouseMoved = EventEmitter.new()
}

-- TYPE DEF
export type Controller = typeof(SurfaceGuiController)
type TargetData = {
	Hit: Vector3,
	Pos: Vector2,
	Gui: SurfaceGui
}

function SurfaceGuiController.KnitStart(self: Controller)
	RunService.RenderStepped:Connect(function()
		self:Update()
	end)
	
	for _, gui in self.Guis do
		self:HandleGui(gui)
	end
end

function SurfaceGuiController.HandleGui(self: Controller, gui: SurfaceGui)
	local clickGrabber = Instance.new("TextButton")
	clickGrabber.BackgroundTransparency = 1
	clickGrabber.Text = ""
	clickGrabber.Active = true
	clickGrabber.Interactable = true
	clickGrabber.Size = UDim2.new(1,0,1,0)
	clickGrabber.Position = UDim2.new(0.5, 0, 0.5, 0)
	clickGrabber.AnchorPoint = Vector2.new(0.5, 0.5)
	clickGrabber.Name = "_surfaceGuiClick"
	clickGrabber.ZIndex = 999999999
	clickGrabber.Parent = gui
	clickGrabber.Visible = true
	
	self._guiClickConns[gui] = {
		clickGrabber.Activated:Connect(function()			
			self.Clicked:Fire(if self.HoverTargetInteractable then self.HoverTarget else nil)
		end),
		clickGrabber.MouseButton1Down:Connect(function()
			if not self.HoverTargetInteractable then
				return
			end
			
			local target = self.HoverTarget
			self._clickTarget = target
			self.ButtonDown:Fire(target)
		end),
		clickGrabber.MouseButton1Up:Connect(function()
			self.ButtonUp:Fire(self._clickTarget)
		end)
	}
	self._guiDestroyConns[gui] = gui.Destroying:Connect(function()
		self._guiDestroyConns[gui]:Disconnect()
		self._guiDestroyConns[gui] = nil
		for _, conn in self._guiClickConns[gui] do
			conn:Disconnect()
		end
		self._guiClickConns[gui] = nil
	end)
end

function SurfaceGuiController.Update(self: Controller)
	local bestDist = math.huge
	local targetData: TargetData? = nil
	for _, gui in SurfaceGuiController.Guis do		
		if not gui.Enabled or not gui.Adornee or not gui.Adornee:IsA("BasePart") then
			continue
		end
		
		local adornee: BasePart = gui.Adornee
		local surfaceCF = adornee.CFrame
		local corner = surfaceCF*(adornee.Size/2)
		local normal = surfaceCF.LookVector
		local cam: Camera = game.Workspace.CurrentCamera
		local ray = cam:ScreenPointToRay(mouse.X, mouse.Y)
		local point, dist = self:DetectCollisionPoint(ray.Origin - corner, ray.Direction, normal)
		if dist < 0 then
			continue
		end
		if dist >= bestDist then
			continue
		end
		point += corner
		
		local rel = (surfaceCF.Rotation + corner):PointToObjectSpace(point)
		
		if rel.X > 0 or rel.Y > 0 or rel.X < -adornee.Size.X or rel.Y < -adornee.Size.Y then
			continue
		end
		
		local pos
		if gui.SizingMode == Enum.SurfaceGuiSizingMode.PixelsPerStud then
			pos = Vector2.new(math.floor(-rel.X*gui.PixelsPerStud), math.floor(-rel.Y*gui.PixelsPerStud))
		elseif gui.SizingMode == Enum.SurfaceGuiSizingMode.FixedSize then
			pos = Vector2.new(math.floor(-rel.X*(gui.CanvasSize.X)/adornee.Size.X), math.floor(-rel.Y*(gui.CanvasSize.Y)/adornee.Size.Y))
		else
			continue
		end
		
		targetData = {
			Hit = point,
			Pos = pos,
			Gui = gui
		}
		bestDist = dist
	end
	
	local oldTargetData = self._targetData
	self._targetData = targetData
	
	if not targetData then
		self:SetHoverTarget(nil)
		return
	end
	
	local gui = targetData.Gui
	local obj, interactable = self:GetHoverObject(gui, targetData.Pos)
	self:SetHoverTarget(obj, interactable)
	
	if obj and interactable and (not oldTargetData or oldTargetData.Pos ~= targetData.Pos) then
		self.MouseMoved:Fire(obj, targetData.Pos)
	end
end

function SurfaceGuiController.GetHoverObject(self: Controller, object: GuiObject | GuiBase, pos: Vector2, _interactable: boolean?): (GuiObject?, boolean)
	if _interactable == nil then
		_interactable = true
	end
	if object:IsA("GuiObject") then
		_interactable = _interactable and object.Interactable
	end
	
	local children = object:GetChildren()
	
	local folderRemaining = true
	while folderRemaining do
		folderRemaining = false
		local addition = {}
		for i = #children, 1, -1 do
			local child = children[i]
			if not child:IsA("Folder") then
				continue
			end
			
			table.remove(children, i)
			for _, newChild in child:GetChildren() do
				table.insert(addition, newChild)
			end
		end
		
		for _, a in addition do
			table.insert(children, a)
			
			if a:IsA("Folder") then
				folderRemaining = true
			end
		end
	end
	
	local guis = {} :: {GuiObject}
	for _, child in children do
		if not (child:IsA("GuiObject")) or not child.Visible then
			continue
		end
		
		if child.Name == "_surfaceGuiClick" and child.Parent and child.Parent:IsA("SurfaceGui") then
			continue
		end
		
		local added = false
		for i = 1, #guis do
			local other = guis[i]
			if other.ZIndex <= child.ZIndex then
				table.insert(guis, i, child)
				added = true
				break
			end
		end
		
		if not added then
			table.insert(guis, child)
		end
	end
	
	for _, gui in guis do
		local mouseIn = self:IsPointInObject(gui, pos)
		if not gui.ClipsDescendants or mouseIn then
			local hoverObj, interactable = self:GetHoverObject(gui, pos, _interactable)
			if hoverObj then
				return hoverObj, interactable
			end
		end
		if gui.Active and mouseIn then
			return gui, (_interactable and gui.Interactable) :: boolean
		end
	end
	return nil, false
end

function SurfaceGuiController.IsPointInObject(self: Controller, object: GuiObject, pos: Vector2): boolean
	return 
		pos.X >= object.AbsolutePosition.X and
		pos.Y >= object.AbsolutePosition.Y and
		pos.X <= object.AbsoluteSize.X + object.AbsolutePosition.X and
		pos.Y <= object.AbsoluteSize.Y + object.AbsolutePosition.Y
end

function SurfaceGuiController.SetHoverTarget(self: Controller, target: GuiObject?, interactable: boolean?)
	if self.HoverTarget == target then
		return
	end
	
	local old = self.HoverTarget
	self.HoverTarget = target
	self.HoverTargetInteractable = interactable
	self.HoverTargetChanged:Fire(target, old)
end

function SurfaceGuiController.HandlesGui(self: Controller, gui: GuiBase)
	return not not table.find(self.Guis, gui :: SurfaceGui)
end

function SurfaceGuiController.DetectCollisionPoint(self: Controller, origin: Vector3, direction: Vector3, normal: Vector3): (Vector3, number)
	local dist = normal:Dot(origin)/(normal:Dot(direction))
	return origin - dist*direction, -dist
end

function SurfaceGuiController.ShouldHandle(self: Controller, object: GuiObject): boolean
	for _, override in self._overrides do
		if object:IsDescendantOf(override) then
			return true
		end
	end
	
	local gui = object:FindFirstAncestorWhichIsA("SurfaceGui")
	return (gui and self:HandlesGui(gui)) :: boolean
end

function SurfaceGuiController.ConnectClick(self: Controller, bttn: GuiButton, callback: ()->(), forceScreenGui: boolean?): EventEmitter.Connection|RBXScriptConnection
	if not forceScreenGui and not self:ShouldHandle(bttn) then
		return bttn.Activated:Connect(callback)
	end
	return self.Clicked:Connect(function(target)
		if target == bttn then
			callback()
		end
	end)
end

function SurfaceGuiController.ConnectHover(self: Controller, bttn: GuiObject, callback: ()->(), forceScreenGui: boolean?): EventEmitter.Connection|RBXScriptConnection
	if not forceScreenGui and not self:ShouldHandle(bttn) then
		return bttn.MouseEnter:Connect(callback)
	end
	return self.HoverTargetChanged:Connect(function(target, old)
		if target == bttn and self.HoverTargetInteractable then
			callback()
		end
	end)
end

function SurfaceGuiController.ConnectHoverEnd(self: Controller, bttn: GuiObject, callback: ()->(), forceScreenGui: boolean?): EventEmitter.Connection|RBXScriptConnection
	if not forceScreenGui and not self:ShouldHandle(bttn) then
		return bttn.MouseLeave:Connect(callback)
	end
	return self.HoverTargetChanged:Connect(function(target, old)
		if old == bttn then
			callback()
		end
	end)
end

function SurfaceGuiController.ConnectButtonDown(self: Controller, bttn: GuiButton, callback: (number, number)->(), forceScreenGui: boolean?): EventEmitter.Connection|RBXScriptConnection
	if not forceScreenGui and not self:ShouldHandle(bttn) then
		return bttn.MouseButton1Down:Connect(callback)
	end
	return self.ButtonDown:Connect(function(target)
		if target == bttn and self._targetData then
			callback(self._targetData.Pos.X, self._targetData.Pos.Y)
		end
	end)
end

function SurfaceGuiController.ConnectButtonUp(self: Controller, bttn: GuiButton, callback: ()->(), forceScreenGui: boolean?): EventEmitter.Connection|RBXScriptConnection
	if not forceScreenGui and not self:ShouldHandle(bttn) then
		return bttn.MouseButton1Up:Connect(callback)
	end
	return self.ButtonUp:Connect(function(target)
		if target == bttn then
			callback()
		end
	end)
end

function SurfaceGuiController.ConnectMouseMove(self: Controller, bttn: GuiObject, callback: (number, number)->(), forceScreenGui: boolean?): EventEmitter.Connection|RBXScriptConnection
	if not forceScreenGui and not self:ShouldHandle(bttn) then
		return bttn.MouseMoved:Connect(callback)
	end
	return self.MouseMoved:Connect(function(target, pos)
		if target == bttn then
			callback(pos.X, pos.Y)
		end
	end)
end

return SurfaceGuiController