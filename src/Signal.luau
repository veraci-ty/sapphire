--!strict
--!optimize 2

export type Unsubscribe = () -> ()

type Listener<T> = (T?) -> ()

export type Signal<T> = {
	subscribe: (self: Signal<T>, fn: Listener<T>) -> Unsubscribe,
	fire: (self: Signal<T>, payload: T?) -> (),
}

@native
local function create<T>(): Signal<T>
	local subscribers: { Listener<T> } = {}

	local function subscribe(self: Signal<T>, fn: Listener<T>): Unsubscribe
		table.insert(subscribers, fn)
		return function()
			local idx = table.find(subscribers, fn)
			if idx then
				local n = #subscribers
				subscribers[idx] = subscribers[n]
				subscribers[n] = nil
			end
		end
	end

	local function fire(self: Signal<T>, payload: T?)
		local n = #subscribers
		if n == 0 then
			return
		end
		local copy = table.create(n)
		for i = 1, n do
			copy[i] = subscribers[i]
		end
		for i = 1, n do
			local fn = copy[i]
			pcall(fn, payload)
		end
	end

	return {
		subscribe = subscribe,
		fire = fire,
	} :: any
end

return {
	create = create,
}