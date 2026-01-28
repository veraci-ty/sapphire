--!strict
--!optimize 2

local Types = require "./Types"
local Atom = require "./Atom"
local Store = require "./Store"
local Computed = require "./Computed"
local Batch = require "./Batch"
local SnapshotMod = require "./Snapshot"
local Tracker = require "./Tracker"
local Pool = require "./Pool"
local Storage = require "./Storage"

export type Unsubscribe = Types.Unsubscribe
export type Atom<T> = Types.Atom<T>
export type Store<K, V> = Types.Store<K, V>
export type Computed<T> = Types.Computed<T>
export type Snapshot<K, V> = Types.Snapshot<K, V>

type ComputedHandle<T> = { get: () -> T; _signal: any }

local function isComputedHandle(x: any): boolean
	return type(x) == "table" and type(x.get) == "function" and x._signal ~= nil
end

local function isStore(x: any): boolean
	return type(x) == "table" and x._data ~= nil and x._signal ~= nil
end

local function unifiedGet(storeOrAtomOrComputed: any, key: any): any
	if key ~= nil then
		local s = storeOrAtomOrComputed
		local scope = Tracker.getScope()
		if scope and isStore(s) then
			Computed.recordDep(scope, s)
		end
		return Store.get(s, key)
	end
	local x = storeOrAtomOrComputed
	if isStore(x) then
		error("Sapphire.get(store, key) requires a key", 2)
	end
	local scope = Tracker.getScope()
	if scope then
		if isComputedHandle(x) then
			Computed.recordDep(scope, x)
			return x:get()
		end
		if type(x) == "table" and x._signal and not isStore(x) then
			Computed.recordDep(scope, x)
		end
	end
	if isComputedHandle(x) then
		return x:get()
	end
	return Atom.get(x)
end

local function unifiedPeek(storeOrAtomOrComputed: any, key: any): any
	if key ~= nil then
		return Store.get(storeOrAtomOrComputed, key)
	end
	local x = storeOrAtomOrComputed
	if isStore(x) then
		error("Sapphire.peek(store, key) requires a key", 2)
	end
	if isComputedHandle(x) then
		return Computed.peek(x)
	end
	return Atom.peek(x)
end

local Sapphire = {
	Atom = (nil :: any) :: Atom<any>,
	Store = (nil :: any) :: Store<any, any>,
	atom = Atom.atom,
	get = unifiedGet,
	set = function(x: any, a: any, b: any)
		if isStore(x) then
			Store.set(x, a, b)
		else
			Atom.set(x, a)
		end
	end,
	update = function(x: any, a: any, b: any)
		if isStore(x) then
			Store.update(x, a, b)
		else
			Atom.update(x, a :: (any) -> any)
		end
	end,
	subscribe = function(x: any, fn: any, key: any): Unsubscribe
		if isStore(x) then
			return Store.subscribe(x, fn)
		end
		return Atom.subscribe(x, fn)
	end,
	peek = unifiedPeek,
	store = Store.store,
	keys = Store.keys,
	snapshot = function(s: any, deep: any)
		return Store.snapshot(s, deep)
	end,
	computed = Computed.computed,
	batch = Batch.batch,
	freezeCopy = SnapshotMod.freezeCopy,
	diff = SnapshotMod.diff,
	untrack = Tracker.untrack,
	Pool = Pool,
	Storage = Storage,
}

Sapphire.Atom = (nil :: any) :: Atom<any>
Sapphire.Store = (nil :: any) :: Store<any, any>

return Sapphire