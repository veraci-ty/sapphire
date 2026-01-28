--!strict
--!optimize 2

export type Snapshot<K, V> = { [K]: V }

type Dict = { [any]: any }

@native
local function shallowCopy<K, V>(t: { [K]: V }): { [K]: V }
	local out: { [K]: V } = {}
	for k, v in pairs(t) do
		out[k] = v
	end
	return out
end

@native
local function deepCopy(t: Dict): Dict
	local out: Dict = {}
	for k, v in pairs(t) do
		if type(v) == "table" and not table.isfrozen(v) then
			out[k] = deepCopy(v :: Dict)
		else
			out[k] = v
		end
	end
	return out
end

@native
local function freezeCopy<K, V>(t: { [K]: V }, deep: boolean?): { [K]: V }
	local c = if deep then deepCopy(t :: Dict) else shallowCopy(t)
	return table.freeze(c) :: { [K]: V }
end

@native
local function snapshot<K, V>(data: { [K]: V }, deep: boolean?): Snapshot<K, V>
	local c = if deep then deepCopy(data :: Dict) else shallowCopy(data)
	return table.freeze(c) :: Snapshot<K, V>
end

export type DiffResult<K> = {
	added: { K },
	changed: { K },
	removed: { K },
}

@native
local function diff<K, V>(a: Snapshot<K, V>, b: Snapshot<K, V>): DiffResult<K>
	local added: { K } = {}
	local changed: { K } = {}
	local removed: { K } = {}
	local seen: { [K]: boolean } = {}

	for k in pairs(a) do
		seen[k] = true
		local bv = (b :: any)[k]
		if bv == nil then
			table.insert(removed, k)
		elseif a[k] ~= bv then
			table.insert(changed, k)
		end
	end
	for k in pairs(b) do
		if not seen[k] then
			table.insert(added, k)
		end
	end
	return { added = added, changed = changed, removed = removed }
end

return {
	shallowCopy = shallowCopy,
	deepCopy = deepCopy,
	freezeCopy = freezeCopy,
	snapshot = snapshot,
	diff = diff,
}