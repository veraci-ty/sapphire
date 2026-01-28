--!strict
--!optimize 2

local Signal = require "./Signal"
local Batch = require "./Batch"
local SnapshotMod = require "./Snapshot"
local Types = require "./Types"

type Store<K, V> = Types.Store<K, V>
type Snapshot<K, V> = SnapshotMod.Snapshot<K, V>
type Unsubscribe = Types.Unsubscribe

local pending: { [Store<any, any>]: boolean } = {}
local flushScheduled = false

local function flushPending()
	flushScheduled = false
	local todo: { Store<any, any> } = {}
	for s in pairs(pending) do
		todo[#todo + 1] = s
	end
	table.clear(pending)
	for _, s in ipairs(todo) do
		table.clear(s._dirtyKeys)
		s._signal:fire(nil)
	end
end

local function schedulePropagation<K, V>(s: Store<K, V>)
	if pending[s] then
		return
	end
	pending[s] = true
	if not flushScheduled then
		flushScheduled = true
		Batch.enqueue(flushPending)
	end
end

local function propagate<K, V>(s: Store<K, V>)
	table.clear(s._dirtyKeys)
	s._signal:fire(nil)
end

local function store<K, V>(initial: { [K]: V }): Store<K, V>
	local data: { [K]: V } = {}
	for k, v in pairs(initial) do
		data[k] = v
	end
	local sig = Signal.create()
	local s: Store<K, V> = {
		_data = data,
		version = 0,
		_dirtyKeys = {},
		_subscribers = {} :: any,
		_signal = sig,
	}
	return s
end

local function get<K, V>(s: Store<K, V>, k: K): V?
	return s._data[k]
end

local function set<K, V>(s: Store<K, V>, k: K, v: V)
	local prev = s._data[k]
	if prev == v and (type(v) ~= "table" or table.isfrozen(v)) then
		return
	end
	s._data[k] = v
	s.version += 1
	s._dirtyKeys[k] = true
	if Batch.isBatching() then
		schedulePropagation(s)
	else
		propagate(s)
	end
end

local function update<K, V>(s: Store<K, V>, k: K, fn: (V?) -> V)
	set(s, k, fn(s._data[k]))
end

local function keys<K, V>(s: Store<K, V>): { K }
	local out: { K } = {}
	for k in pairs(s._data) do
		out[#out + 1] = k
	end
	return out
end

local function snapshot<K, V>(s: Store<K, V>, deep: boolean?): Snapshot<K, V>
	return SnapshotMod.snapshot(s._data, deep)
end

local function subscribe<K, V>(s: Store<K, V>, fn: (K?, V?) -> ()): Unsubscribe
	return s._signal:subscribe(fn)
end

return {
	store = store,
	get = get,
	set = set,
	update = update,
	keys = keys,
	snapshot = snapshot,
	subscribe = subscribe,
}