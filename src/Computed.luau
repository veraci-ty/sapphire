--!strict
--!optimize 2

local Signal = require "./Signal"
local Batch = require "./Batch"
local Tracker = require "./Tracker"
local Report = require "./Report"
local Types = require "./Types"

type Computed<T> = Types.Computed<T>
type Unsubscribe = Types.Unsubscribe

type Source = { _signal: { subscribe: (any, (...any) -> ()) -> Unsubscribe } }

export type ComputedHandle<T> = {
	get: (self: ComputedHandle<T>) -> T,
	destroy: (self: ComputedHandle<T>) -> (),
	_signal: any,
	_node: Computed<T>,
}

local function hasChanged(old: any, new: any): boolean
	return old ~= new or (type(new) == "table" and not table.isfrozen(new))
end

local function unsubscribeAll(c: Computed<any>)
	for _, fn in c._unsubscribes do
		fn()
	end
	table.clear(c._unsubscribes)
	table.clear(c._deps)
end

local function invalidate(c: Computed<any>)
	if c.dirty or c.destroyed then
		return
	end
	c.dirty = true
	c._signal:fire()
end

local function recordDep(c: Computed<any>, source: Source)
	if c.destroyed or c._deps[source] then
		return
	end
	c._deps[source] = true
	table.insert(c._unsubscribes, source._signal:subscribe(function()
		invalidate(c)
	end))
end

local function evaluate<T>(c: Computed<T>): T
	if c.destroyed then
		return Tracker.untrack(c._fn)
	end
	unsubscribeAll(c)
	Tracker.pushScope(c)
	local ok, result = pcall(c._fn)
	Tracker.popScope()
	if not ok then
		error(result, 0)
	end
	c._cache = result
	c.dirty = false
	return result
end

local function read<T>(c: Computed<T>): T
	if c.destroyed or c.dirty then
		return evaluate(c)
	end
	return c._cache :: T
end

local function destroy<T>(c: Computed<T>)
	if c.destroyed then
		return
	end
	c.destroyed = true
	unsubscribeAll(c)
	local watcher = c._watcher
	c._watcher = nil
	if watcher then
		watcher()
	end
	c._signal:clear()
	c._listeners:clear()
	c._cache = nil
	c._last = nil
end

local function computed<T>(fn: () -> T): ComputedHandle<T>
	local c: Computed<T> = {
		_fn = fn,
		_cache = nil,
		dirty = true,
		destroyed = false,
		_deps = {},
		_unsubscribes = {},
		_signal = Signal.create(),
		_listeners = Signal.create(),
		_watcher = nil,
		_last = nil,
		_notify = nil,
	}
	return {
		get = function(self: ComputedHandle<T>): T
			return read(c)
		end,
		destroy = function(self: ComputedHandle<T>)
			destroy(c)
		end,
		_signal = c._signal,
		_node = c,
	}
end

local function notify<T>(c: Computed<T>)
	if c.destroyed then
		return
	end
	local ok, value = xpcall(read, Report.traceback, c)
	if not ok then
		Report.report(value)
		return
	end
	if hasChanged(c._last, value) then
		c._last = value
		c._listeners:fire(value)
	end
end

local function subscribe<T>(handle: ComputedHandle<T>, fn: (T) -> ()): Unsubscribe
	local c = handle._node
	if c.destroyed then
		return function() end
	end
	if not c._watcher then
		c._last = Tracker.untrack(function(): T
			return read(c)
		end)
		local job = c._notify
		if not job then
			job = function()
				notify(c)
			end
			c._notify = job
		end
		c._watcher = c._signal:subscribe(function()
			Batch.begin()
			Batch.enqueue(c, job :: () -> ())
			Batch.finish()
		end)
	end
	local unsubscribe = c._listeners:subscribe(fn)
	return function()
		unsubscribe()
		if c._listeners:count() == 0 then
			local watcher = c._watcher
			c._watcher = nil
			if watcher then
				watcher()
			end
		end
	end
end

local function peek<T>(handle: ComputedHandle<T>): T
	return Tracker.untrack(function(): T
		return read(handle._node)
	end)
end

local function isHandle(x: any): boolean
	return type(x) == "table" and type(x.get) == "function" and type(x.destroy) == "function" and x._node ~= nil
end

return {
	computed = computed,
	peek = peek,
	subscribe = subscribe,
	destroy = function<T>(handle: ComputedHandle<T>)
		destroy(handle._node)
	end,
	isHandle = isHandle,
	recordDep = recordDep,
	evaluate = evaluate,
}
