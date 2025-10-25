--!strict
-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- CLASSES
local ParentClass = require(ReplicatedStorage.BaseClass)

local Quota = {}
Quota.__index = Quota
setmetatable(Quota, ParentClass)

-- TYPEDEF
export type Reservation = {
	amount: number
}
export type Class = typeof(setmetatable({}::{
	max: number,
	expire: number,
	reservations: {Reservation},
	usages: {{number}},
	preReservations: {Reservation}
}, Quota)) & ParentClass.Class

function Quota.new(max: number, expire: number): Class
	local self = setmetatable({}, Quota) :: Class
	self:_init(max, expire)
	
	return self
end

function Quota._init(self: Class, max: number, expire: number)
	ParentClass._init(self)
	
	self.max = max
	self.expire = expire
	self.reservations = setmetatable({}, {__mode = "k"}) :: {Reservation} -- sometimes I hate the linter
	self.usages = {} -- {expire, amount}
	self.preReservations = {}
end

function Quota._updateUsages(self: Class)
	local t = tick()
	local c = 0
	for i = #self.usages, 1, -1 do
		local usage = self.usages[i]
		if usage[1] < t then -- has expired
			table.remove(self.usages, i)
		else
			c += usage[2]
		end
	end
	return c
end

--[[
Parameters: ignorePre boolean (whether or not to ignore pre-reservations)
Returns: amount number (the amount of quota remaining)
]]
function Quota.CalculateFree(self: Class, ignorePre: boolean?): number
	local used = self:_updateUsages()
	local amt = self.max - used
	for _, reservation in self.reservations do
		amt -= reservation.amount
	end
	if not ignorePre then
		for _, preReservation in self.preReservations do
			amt -= preReservation.amount
		end
	end
	return math.max(0, amt)
end

--[[
Parameters: amount number (the amount to reserve)
Returns: reservation Reservation (errors if there was not enough space) 
]]
function Quota.Reserve(self: Class, amount: number): Reservation
	local free = self:CalculateFree()
	if free < amount then
		error(`NOT ENOUGH SPACE TO RESERVE {amount} (ONLY {free} FREE)`)
	end
	local reservation = {
		amount = amount
	}
	table.insert(self.reservations, reservation)
	return reservation
end

--[[
Parameters: reservation Reservation (the reservation to forgive)
Returns: if the reservation was still active
]]
function Quota.ForgiveReservation(self: Class, reservation: Reservation): boolean
	local i = table.find(self.reservations, reservation)
	if not i then
		return false
	end
	table.remove(self.reservations, i)
	return true
end

--[[
Parameters: reservation Reservation
Returns: active boolean (whether or not the reservation is active)
]]
function Quota.IsReservationActive(self: Class, reservation: Reservation): boolean
	return not not table.find(self.reservations, reservation)
end

--[[
Parameters:
	reservation Reservation (the reservation to fulfill),
	fulfillAmount optional number (how much of the reservation to fulfil, defaults to the entire reservation)
Returns: if the reservation was still active
]]
function Quota.FulfillReservation(self: Class, reservation: Reservation, fulfillAmount: number?): boolean
	if not fulfillAmount or fulfillAmount >= reservation.amount then
		local forgiven = self:ForgiveReservation(reservation)
		if forgiven then
			self:Use(reservation.amount)
		end
		return forgiven
	end
	
	if not self:IsReservationActive(reservation) then
		return false
	end
	
	reservation.amount -= fulfillAmount
	self:Use(fulfillAmount)
	return true
end

--[[
Parameters: amount number (the amount to use)
Returns: success boolean (if that much could be used)
]]
function Quota.Use(self: Class, amount: number): boolean
	local remaining = self:CalculateFree()
	if remaining < amount then
		return false
	end
	
	local usage = {
		tick() + self.expire,
		amount
	}
	table.insert(self.usages, usage)
	
	return true
end

--[[
Parameters: amount number (the amount of quota to pre-reserve)
Returns: reservation
]]
function Quota.YieldUntilFree(self: Class, amount: number)
	local preReservation = {amount = amount}
	table.insert(self.preReservations, preReservation)
	while self.preReservations[1] ~= preReservation or self:CalculateFree(true) < amount do
		wait(0.1)
	end
	table.remove(self.preReservations, 1)
	table.insert(self.reservations, preReservation)
	return preReservation
end

return Quota