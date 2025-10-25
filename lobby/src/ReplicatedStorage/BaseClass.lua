--!strict
local BaseClass = {}
BaseClass.__index = BaseClass

-- TYPE DEF
export type Class = typeof(setmetatable({}::{

}, BaseClass))

export type GenericClass = typeof(setmetatable({}, {} :: any))

function BaseClass.new(): Class
	error(`Attempt to create object of abstract class {script.Name}.`)
end

function BaseClass._init(self: Class)

end

function BaseClass.IsA(self: Class, otherClass: GenericClass): boolean
	local meta = getmetatable(self)
	while meta do
		if meta == otherClass :: any then
			return true
		end
		
		meta = getmetatable(meta)
	end
	return false
end


return BaseClass