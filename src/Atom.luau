--!strict
--!optimize 2

local Signal = require "./Signal"
local Batch = require "./Batch"
local Types = require "./Types"

type Atom<T> = Types.Atom<T>
type Unsubscribe = Types.Unsubscribe

local function hasChanged(old: any, new: any): boolean
	return old ~= new or (type(new) == "table" and not table.isfrozen(new))
end

local function atom<T>(initial: T): Atom<T>
	local listeners = Signal.create()
	local a: Atom<T> = {
		value = initial,
		version = 0,
		_signal = Signal.create(),
		_listeners = listeners,
		_notify = function() end,
	}
	a._notify = function()
		listeners:fire(a.value)
	end
	return a
end

local function get<T>(a: Atom<T>): T
	return a.value
end

local function set<T>(a: Atom<T>, v: T)
	if not hasChanged(a.value, v) then
		return
	end
	a.value = v
	a.version += 1
	Batch.begin()
	a._signal:fire()
	Batch.enqueue(a, a._notify)
	Batch.finish()
end

local function update<T>(a: Atom<T>, fn: (T) -> T)
	set(a, fn(a.value))
end

local function subscribe<T>(a: Atom<T>, fn: (T) -> ()): Unsubscribe
	return a._listeners:subscribe(fn)
end

local function peek<T>(a: Atom<T>): T
	return a.value
end

return {
	atom = atom,
	get = get,
	set = set,
	update = update,
	subscribe = subscribe,
	peek = peek,
}
