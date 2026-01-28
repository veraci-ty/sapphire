--!strict
--!optimize 2

export type Storage<K, V> = {
	capacity: number,
	size: number,
	getIndex: (self: Storage<K, V>, k: K) -> number?,
	getByIndex: (self: Storage<K, V>, i: number) -> V?,
	get: (self: Storage<K, V>, k: K) -> V?,
	set: (self: Storage<K, V>, k: K, v: V) -> number,
	remove: (self: Storage<K, V>, k: K) -> boolean,
	dirtyIndices: (self: Storage<K, V>) -> { number },
	clearDirty: (self: Storage<K, V>) -> (),
}

local function storage<K, V>(capacity: number): Storage<K, V>
	local keys = table.create(capacity) :: { K }
	local values = table.create(capacity) :: { V }
	local keyToIndex: { [K]: number } = {}
	local dirty: { [number]: boolean } = {}
	local sizeRef = { n = 0 }
	local instance: any = nil

	local function getIndex(self: Storage<K, V>, k: K): number?
		return keyToIndex[k]
	end

	local function getByIndex(self: Storage<K, V>, i: number): V?
		if i < 1 or i > sizeRef.n then
			return nil
		end
		return values[i]
	end

	local function get(self: Storage<K, V>, k: K): V?
		local i = keyToIndex[k]
		if not i then
			return nil
		end
		return values[i]
	end

	local function set(self: Storage<K, V>, k: K, v: V): number
		local existing = keyToIndex[k]
		if existing then
			values[existing] = v
			dirty[existing] = true
			return existing
		end
		if sizeRef.n >= capacity then
			error("Storage capacity exceeded", 2)
		end
		sizeRef.n += 1
		local idx = sizeRef.n
		keys[idx] = k
		values[idx] = v
		keyToIndex[k] = idx
		dirty[idx] = true
		if instance then
			instance.size = sizeRef.n
		end
		return idx
	end

	local function remove(self: Storage<K, V>, k: K): boolean
		local i = keyToIndex[k]
		if not i then
			return false
		end
		local last = sizeRef.n
		if i < last then
			local lastK = keys[last]
			keys[i] = lastK
			values[i] = values[last]
			keyToIndex[lastK] = i
			if dirty[last] then
				dirty[i] = true
				dirty[last] = nil
			end
		else
			dirty[i] = nil
		end
		keys[last] = nil :: any
		values[last] = nil :: any
		keyToIndex[k] = nil
		sizeRef.n -= 1
		if instance then
			instance.size = sizeRef.n
		end
		return true
	end

	local function dirtyIndices(self: Storage<K, V>): { number }
		local out: { number } = {}
		for i = 1, sizeRef.n do
			if dirty[i] then
				out[#out + 1] = i
			end
		end
		return out
	end

	local function clearDirty(self: Storage<K, V>)
		table.clear(dirty)
	end

	local s = {
		capacity = capacity,
		size = 0,
		getIndex = getIndex,
		getByIndex = getByIndex,
		get = get,
		set = set,
		remove = remove,
		dirtyIndices = dirtyIndices,
		clearDirty = clearDirty,
	} :: any
	instance = s
	return s
end

return {
	storage = storage,
}