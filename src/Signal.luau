--!strict
--!optimize 2

local Report = require "./Report"

export type Unsubscribe = () -> ()

type Listener = (...any) -> ()

type Connection = {
	fn: Listener,
	connected: boolean,
}

export type Signal = {
	subscribe: (self: Signal, fn: Listener) -> Unsubscribe,
	fire: (self: Signal, ...any) -> (),
	count: (self: Signal) -> number,
	clear: (self: Signal) -> (),
}

local function create(): Signal
	local connections: { Connection } = {}

	local function subscribe(self: Signal, fn: Listener): Unsubscribe
		local connection: Connection = { fn = fn, connected = true }
		table.insert(connections, connection)
		return function()
			if not connection.connected then
				return
			end
			connection.connected = false
			local idx = table.find(connections, connection)
			if idx then
				table.remove(connections, idx)
			end
		end
	end

	local function fire(self: Signal, ...: any)
		local n = #connections
		if n == 0 then
			return
		end
		local snapshot = table.move(connections, 1, n, 1, table.create(n))
		for i = 1, n do
			local connection = snapshot[i]
			if connection.connected then
				local ok, err = xpcall(connection.fn :: (...any) -> ...any, Report.traceback, ...)
				if not ok then
					Report.report(err)
				end
			end
		end
	end

	local function count(self: Signal): number
		return #connections
	end

	local function clear(self: Signal)
		for _, connection in connections do
			connection.connected = false
		end
		table.clear(connections)
	end

	return {
		subscribe = subscribe,
		fire = fire,
		count = count,
		clear = clear,
	}
end

return {
	create = create,
}
