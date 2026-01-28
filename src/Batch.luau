--!strict
--!optimize 2

local batchDepth = 0 :: number
local batching = false
local queue: { () -> () } = {}

local function flush()
	while #queue > 0 do
		local fn = table.remove(queue, 1)
		if fn then
			pcall(fn)
		end
	end
end

local function enqueue(fn: () -> ())
	table.insert(queue, fn)
end

local function isBatching(): boolean
	return batching
end

local function batch(fn: () -> ())
	batchDepth += 1
	if batchDepth == 1 then
		batching = true
	end
	local results = { pcall(fn) }
	local ok = results[1]
	local err = results[2]
	batchDepth -= 1
	if batchDepth == 0 then
		batching = false
		flush()
	end
	if not ok then
		error(tostring(err), 2)
	end
end

return {
	batch = batch,
	enqueue = enqueue,
	isBatching = isBatching,
}