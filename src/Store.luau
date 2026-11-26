--!strict
--!optimize 2

local Signal = require "./Signal"
local Batch = require "./Batch"
local SnapshotMod = require "./Snapshot"
local Types = require "./Types"

type Store<K, V> = Types.Store<K, V>
type Snapshot<K, V> = SnapshotMod.Snapshot<K, V>
type Unsubscribe = Types.Unsubscribe

local function store<K, V>(initial: { [K]: V }): Store<K, V>
	local data: { [K]: V } = {}
	for k, v in initial :: { [any]: any } do
		data[k] = v
	end
	local listeners = Signal.create()
	local s: Store<K, V> = {
		_data = data,
		version = 0,
		_dirtyKeys = {},
		_dirtyOrder = {},
		_signal = Signal.create(),
		_listeners = listeners,
		_notify = function() end,
	}
	s._notify = function()
		local order = table.clone(s._dirtyOrder)
		table.clear(s._dirtyOrder)
		table.clear(s._dirtyKeys)
		for _, k in order do
			listeners:fire(k, s._data[k])
		end
	end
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
	if not s._dirtyKeys[k] then
		s._dirtyKeys[k] = true
		table.insert(s._dirtyOrder, k)
	end
	Batch.begin()
	s._signal:fire()
	Batch.enqueue(s, s._notify)
	Batch.finish()
end

local function update<K, V>(s: Store<K, V>, k: K, fn: (V?) -> V)
	set(s, k, fn(s._data[k]))
end

local function keys<K, V>(s: Store<K, V>): { K }
	local out: { K } = {}
	for k in s._data :: { [any]: any } do
		table.insert(out, k)
	end
	return out
end

local function snapshot<K, V>(s: Store<K, V>, deep: boolean?): Snapshot<K, V>
	return SnapshotMod.snapshot(s._data, deep)
end

local function subscribe<K, V>(s: Store<K, V>, fn: (K?, V?) -> (), key: K?): Unsubscribe
	if key == nil then
		return s._listeners:subscribe(fn)
	end
	return s._listeners:subscribe(function(k: K?, v: V?)
		if k == key then
			fn(k, v)
		end
	end)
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
