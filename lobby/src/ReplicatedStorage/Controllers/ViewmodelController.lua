--!strict
-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- MODULES
local Knit = require(ReplicatedStorage.Packages.Knit)

-- CONSTANTS
local player = Players.LocalPlayer
local Assets = ReplicatedStorage.Assets

-- CLASSES
local Spring = require(ReplicatedStorage.Packages.Spring)
local Camera = require(ReplicatedStorage.Classes.Core.Camera)

-- INITIALIZATION


-- CONTROLLER DEF
local ViewmodelController = {
	Name = "ViewmodelController",
	_viewmodel = nil :: Viewmodel?,
	_viewmodelItem = nil :: ViewmodelItem?,
	_descendantConn = nil :: RBXScriptConnection?,
	_shirt = nil :: Shirt?,
	_itemHidden = false,
	Config = {
		MaxSwayAngle = math.rad(6.5),
		SwayScale = 0.125,
		ViewmodelScale = 0.183,
		OffsetApplication = 0.5
	},
	_viewmodelSpring = Spring.new({
		Speed = 4,
		Dampening = 6.35,
		Force = 150,
		Mass = 5,
		Target = Vector3.zero,
		Velocity = Vector3.zero,
		Position = Vector3.zero
	}),
	_rootCF = nil :: CFrame?,
	_camLightPrt = Instance.new("Part", game.Workspace.CurrentCamera)
}


export type ViewmodelItem = Model & {
	Joints: Folder
}

export type Viewmodel = typeof(Assets.Models.Viewmodel)

-- TYPE DEF
export type Controller = typeof(ViewmodelController)

function ViewmodelController.KnitStart(self: Controller)
	task.spawn(function()
		local char = player.Character or player.CharacterAdded:Wait()
		local shirt = char:FindFirstChildWhichIsA("Shirt")
		while not shirt do
			char.ChildAdded:Wait()
			shirt = char:FindFirstChildWhichIsA("Shirt")
		end
		self._shirt = shirt
		if self._viewmodel then
			local newShirt = shirt:Clone()
			newShirt.Parent = self._viewmodel
		end
	end)
	
	self._camLightPrt.Name = "CamLightPart"
	self._camLightPrt.Transparency = 1
	self._camLightPrt.Anchored = true
	self._camLightPrt.CanCollide = false
	self._camLightPrt.CanQuery = false
	self._camLightPrt.CanTouch = false
	
	local smallLight = script.SmallLight:Clone()
	smallLight.Enabled = true
	smallLight.Parent = self._camLightPrt
	
end

function ViewmodelController.GetCamLightPart(self: Controller)
	return self._camLightPrt
end

function ViewmodelController.Update(self: Controller, currentCamera: Camera.Class?, camCF: CFrame, deltaTime: number): CFrame
	if not currentCamera or not currentCamera.IncludeViewmodel then	
		self._camLightPrt.CFrame = CFrame.new(0, 10000, 0)
	else
		self._camLightPrt.CFrame = game.Workspace.CurrentCamera.CFrame
	end
	
	local currentPos = Vector3.new(camCF:ToObjectSpace(self._rootCF or camCF):ToOrientation())
	local magnitude = currentPos.Magnitude
	if magnitude > self.Config.MaxSwayAngle/self.Config.SwayScale then
		currentPos *= self.Config.MaxSwayAngle/(magnitude * self.Config.SwayScale)
	end
	
	self._viewmodelSpring.Position = currentPos
	local p = self._viewmodelSpring:Get()
	local rootCF = camCF:ToWorldSpace(CFrame.fromOrientation(p.X, p.Y, p.Z))
	self._rootCF = rootCF
	
	if not self._viewmodel then
		return camCF
	end

	if not currentCamera or not currentCamera.IncludeViewmodel or self._itemHidden then		
		self._viewmodel.HumanoidRootPart.CFrame = CFrame.new()
		return camCF
	end

	self._viewmodel.HumanoidRootPart.CFrame = rootCF:Lerp(camCF, 1-self.Config.SwayScale).Rotation
		+ currentCamera.cam.CFrame.Position:Lerp(camCF.Position, 1 - self.Config.ViewmodelScale*self.Config.OffsetApplication)
	
	local animOffset = self._viewmodel.HumanoidRootPart.CFrame:ToObjectSpace(self._viewmodel.Camera.CFrame)

	return camCF:ToWorldSpace(animOffset)
end

function ViewmodelController.LoadAnimation(self: Controller, animation: Animation): AnimationTrack
	assert(self._viewmodel, "Cannot call LoadAnimation when there is no viewmodel")
	
	return self._viewmodel.Humanoid.Animator:LoadAnimation(animation)
end

function ViewmodelController.GetViewmodel(self: Controller) : Viewmodel?
	return self._viewmodel
end

function ViewmodelController.GetViewmodelItem(self: Controller) : ViewmodelItem?
	return self._viewmodelItem
end

function ViewmodelController._removeViewmodel(self: Controller)
	if self._viewmodel then
		self._viewmodel:Destroy()
		self._viewmodel = nil
	end
	
	if self._viewmodelItem then
		self._viewmodelItem:Destroy()
		self._viewmodelItem = nil
	end
	
	if self._descendantConn then
		self._descendantConn:Disconnect()
		self._descendantConn = nil
	end
	
	self._viewmodelCF = nil
end

function ViewmodelController._handleDescendant(self: Controller, descendant: BasePart)
	if not descendant:IsA("BasePart") then
		return
	end
	
	descendant.CastShadow = false
	descendant.CollisionGroup = "Viewmodel"
end

function ViewmodelController._createViewmodel(self: Controller, itemName: string): (Viewmodel, ViewmodelItem)
	self:_removeViewmodel()
	
	local itemModel: ViewmodelItem = Assets.Models.ViewmodelItems:FindFirstChild(itemName)
	if not itemModel then
		error("No viewmodel item with name "..itemName)
	end
	
	local viewmodel = Assets.Models.Viewmodel:Clone()
	self._viewmodel = viewmodel
	viewmodel.Parent = game.Workspace
	
	if self._shirt then
		local newShirt = self._shirt:Clone()
		newShirt.Parent = viewmodel
	end
	
	itemModel = itemModel:Clone()
	itemModel.Parent = viewmodel	
	self._viewmodelItem = itemModel
	self._viewmodelCF = nil
	
	for _, descendant in viewmodel:GetDescendants() do
		self:_handleDescendant(descendant)
	end
	
	self._descendantConn = viewmodel.DescendantAdded:Connect(function(descendant)
		self:_handleDescendant(descendant)
	end)
	
	if itemModel:FindFirstChild("Joints") then
		for _, joint in itemModel.Joints:GetChildren() do
			if not joint:IsA("JointInstance") then
				continue
			end
			
			local target = viewmodel:FindFirstChild(joint.Name)
			if target then
				joint.Part0 = target
			else
				warn(`Joint '{joint.Name}' in viewmodel item '{itemName}' has an invalid target.`)
			end
		end
	end
	
	return viewmodel, itemModel
end

return ViewmodelController