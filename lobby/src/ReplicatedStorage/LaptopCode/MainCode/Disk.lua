--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local MiscData = require(ReplicatedStorage.Data.Misc)

local Disk = {}
Disk.SIZE = MiscData.LaptopDiskSize
Disk._used = 0

export type Module = typeof(Disk)

function Disk.Use(self: Module, amount: number)
	if amount < 0 then
		error("Cannot use a negative amount!")
	end
	
	if not self:CanUse(amount) then
		error("Not enough space remaining in the disk to use this.")
	end
	self._used += amount
end

function Disk.Free(self: Module, amount: number)
	if amount < 0 then
		error("Cannot use a negative amount!")
	end
	
	if self:GetUsed() < amount then
		error("Cannot free this amount of disk space as this much is not used!")
	end
	self._used -= amount
end

function Disk.Adjust(self: Module, amount: number)
	if amount > 0 then
		self:Use(amount)
	elseif amount < 0 then
		self:Free(-amount)
	end
end

function Disk.GetUsed(self: Module): number
	return self._used
end

function Disk.GetFree(self: Module): number
	return self.SIZE - self._used
end

function Disk.CanUse(self: Module, amount: number): boolean
	return self.SIZE - self._used >= amount
end

return Disk
