--!strict
--!optimize 2

local Signal = require "./Signal"
local Batch = require "./Batch"
local Types = require "./Types"

type Atom<T> = Types.Atom<T>
type Unsubscribe = Types.Unsubscribe

local pending: { [Atom<any>]: boolean } = {}
local flushScheduled = false

local function flushPending()
	flushScheduled = false
	local todo: { Atom<any> } = {}
	for a in pairs(pending) do
		todo[#todo + 1] = a
	end
	table.clear(pending)
	for _, a in ipairs(todo) do
		if a.dirty then
			a.dirty = false
			a._signal:fire(a.value)
		end
	end
end

@native
local function same<T>(a: T, b: T): boolean
	return a == b
end

local function propagate<T>(a: Atom<T>)
	a.dirty = false
	a._signal:fire(a.value)
end

local function schedulePropagation<T>(a: Atom<T>)
	if pending[a] then
		return
	end
	pending[a] = true
	if not flushScheduled then
		flushScheduled = true
		Batch.enqueue(flushPending)
	end
end

local function atom<T>(initial: T): Atom<T>
	local sig = Signal.create()
	local a: Atom<T> = {
		value = initial,
		version = 0,
		dirty = false,
		_subscribers = {} :: any,
		_signal = sig,
	}
	return a
end

local function get<T>(a: Atom<T>): T
	return a.value
end

local function set<T>(a: Atom<T>, v: T)
	if same(a.value, v) then
		return
	end
	a.value = v
	a.version += 1
	a.dirty = true
	if Batch.isBatching() then
		schedulePropagation(a)
	else
		propagate(a)
	end
end

local function update<T>(a: Atom<T>, fn: (T) -> T)
	set(a, fn(a.value))
end

local function subscribe<T>(a: Atom<T>, fn: (T) -> ()): Unsubscribe
	return a._signal:subscribe(fn)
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