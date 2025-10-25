--!strict

local signal = {}
signal.__index = signal

local connection = {}
connection.__index = connection

function connection.new(signal: Class<...any>, callback: (...any)->()): ActualConnection
	return setmetatable({
		signal = signal,
		callback = callback
	}, connection)
end

function connection.Disconnect(self: Connection)
	(self :: ActualConnection).signal.conns[self] = nil
end

function signal.new<T...>(): Class<T...>
	return setmetatable({_destroyed = false, conns = {}}, signal) :: Class<T...>
end

function signal.Connect<T...>(self: Class<T...>, callback: (T...) -> ()): Connection
	local selfConnection = connection.new(self, callback)
	self.conns[selfConnection] = true

	return selfConnection :: Connection
end

function signal.Once<T...>(self: Class<T...>, callback): Connection
	local selfConnection; selfConnection = connection.new(self, function(...)
		selfConnection:Disconnect()
		callback(...)
	end)

	self.conns[selfConnection] = true

	return selfConnection :: Connection
end

function signal.Wait<T...>(self: Class<T...>): T...
	local waitingCoroutine = coroutine.running()

	local selfConnection; selfConnection = self:Connect(function(...: T...)

		selfConnection:Disconnect()
		task.spawn(waitingCoroutine, ...)
	end)

	return coroutine.yield()
end

function signal.DisconnectAll<T...>(self: Class<T...>)
	table.clear(self.conns)
end

function signal.Destroy<T...>(self: Class<T...>)
	self:DisconnectAll()
	self._destroyed = true
end

function signal.IsDestroyed<T...>(self: Class<T...>)
	return self._destroyed
end

function signal.Fire<T...>(self: Class<T...>, ...: T...)
	for conn, bool in pairs(self.conns) do
		coroutine.resume(coroutine.create(conn.callback), ...)
	end
end

signal.Emit = signal.Fire

export type Class<T...> = typeof(setmetatable({} :: {
	_destroyed: boolean,
	conns: {Connection: boolean}
}, signal))

export type ActualConnection = typeof(setmetatable({}::{
	signal: Class<...any>,
	callback: (...any) -> (),
}, connection))
export type Connection = RBXScriptConnection -- not a great practice but they both have :Disconnect()??
-- (Also I hate the type checker and this makes my life easier)

return signal