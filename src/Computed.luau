--!strict
--!optimize 2

local Signal = require "./Signal"
local Batch = require "./Batch"
local Tracker = require "./Tracker"
local Types = require "./Types"

type Computed<T> = Types.Computed<T>
type Unsubscribe = Types.Unsubscribe

type Source = { _signal: { subscribe: (any, (any?) -> ()) -> Unsubscribe; fire: (any, any?) -> () } }

local pending: { [Computed<any>]: boolean } = {}
local flushScheduled = false

local function flushPending()
	flushScheduled = false
	local todo: { Computed<any> } = {}
	for c in pairs(pending) do
		todo[#todo + 1] = c
	end
	table.clear(pending)
	for _, c in ipairs(todo) do
		if c.dirty then
			c._signal:fire(nil)
		end
	end
end

local function schedulePropagation<T>(c: Computed<T>)
	if pending[c] then
		return
	end
	pending[c] = true
	if not flushScheduled then
		flushScheduled = true
		Batch.enqueue(flushPending)
	end
end

local function unsubscribeAll(c: Computed<any>)
	local unsubs = c._unsubscribes
	if unsubs then
		for _, fn in ipairs(unsubs) do
			fn()
		end
		table.clear(unsubs)
	end
	table.clear(c._deps)
	table.clear(c._sources)
end

local function evaluate<T>(c: Computed<T>): T
	unsubscribeAll(c)
	Tracker.pushScope(c)
	local packed = { pcall(c._fn) } :: { any }
	Tracker.popScope()
	local ok = packed[1]
	if not ok then
		error(tostring(packed[2]), 2)
	end
	local result = packed[2] :: T
	c._cache = result
	c.dirty = false
	return result
end

local function invalidate<T>(c: Computed<T>)
	if c.dirty then
		return
	end
	c.dirty = true
	if Batch.isBatching() then
		schedulePropagation(c)
	else
		c._signal:fire(nil)
	end
end

function recordDep<T>(c: Computed<T>, source: Source)
	if c._deps[source] then
		return
	end
	c._deps[source] = true
	table.insert(c._sources, source)
	local unsub = source._signal:subscribe(function()
		invalidate(c)
	end)
	local u = c._unsubscribes
	if not u then
		u = {}
		c._unsubscribes = u
	end
	table.insert(u :: { (() -> ()) }, unsub)
end

export type ComputedHandle<T> = {
	get: (self: ComputedHandle<T>) -> T,
	_signal: any,
}

local function computed<T>(fn: () -> T): ComputedHandle<T>
	local sig = Signal.create()
	local c: Computed<T> = {
		_fn = fn,
		_cache = nil,
		dirty = true,
		_deps = {} :: any,
		_sources = {},
		_subscribers = {} :: any,
		_signal = sig,
	}
	c._unsubscribes = {} :: any

	local function get(): T
		if c.dirty then
			evaluate(c)
		end
		return c._cache :: T
	end

	return {
		get = get,
		_signal = sig,
	} :: any
end

local function peek<T>(handle: ComputedHandle<T>): T
	return Tracker.untrack(function()
		return handle.get(handle)
	end)
end

return {
	computed = computed,
	peek = peek,
	recordDep = recordDep,
	evaluate = evaluate,
}