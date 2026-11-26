--!strict

local S = require "../src/core"

local failures = 0
local passes = 0

local function check(name: string, condition: boolean)
	if condition then
		passes += 1
	else
		failures += 1
		print("FAIL: " .. name)
	end
end

local counter = (task :: any).reported
local function reported(): number
	return if type(counter) == "function" then counter() else 0
end

do
	local a = S.atom(1)
	local seen: { number } = {}
	S.subscribe(a, function(v: number)
		table.insert(seen, v)
	end)
	S.set(a, 2)
	S.set(a, 2)
	S.set(a, 3)
	check("atom subscribers get each new value once", #seen == 2 and seen[1] == 2 and seen[2] == 3)
end

do
	local a = S.atom(1)
	local c = S.computed(function()
		return S.get(a) * 2
	end)
	local seen: { number } = {}
	S.subscribe(c, function(v: number)
		table.insert(seen, v)
	end)
	S.set(a, 2)
	S.set(a, 3)
	S.set(a, 4)
	check("computed subscribers fire on every change", #seen == 3)
	check("computed subscribers receive the value", seen[1] == 4 and seen[2] == 6 and seen[3] == 8)
end

do
	local n = S.atom(2)
	local parity = S.computed(function()
		return S.get(n) % 2
	end)
	local calls = 0
	S.subscribe(parity, function()
		calls += 1
	end)
	S.set(n, 4)
	check("computed subscribers skip unchanged values", calls == 0)
	S.set(n, 5)
	check("computed subscribers fire when the value changes", calls == 1)
end

do
	local a = S.atom(1)
	local b = S.computed(function()
		return S.get(a) + 1
	end)
	local c = S.computed(function()
		return S.get(a) * 10
	end)
	local d = S.computed(function()
		return { S.get(b), S.get(c) }
	end)
	local glitch = false
	local calls = 0
	S.subscribe(d, function(v: { number })
		calls += 1
		if v[2] ~= (v[1] - 1) * 10 then
			glitch = true
		end
	end)
	S.set(a, 5)
	check("diamond computed notifies once per change", calls == 1)
	check("diamond computed never shows a mixed state", not glitch)
end

do
	local a = S.atom(1)
	local hidden = S.atom(100)
	local inner = S.computed(function()
		return S.get(a) + S.untrack(function()
			return S.get(hidden)
		end)
	end)
	local outerRuns = 0
	local outer = S.computed(function()
		outerRuns += 1
		return S.get(inner)
	end)
	local calls = 0
	S.subscribe(outer, function()
		calls += 1
	end)
	local runsBefore = outerRuns
	S.set(hidden, 200)
	check("untrack inside a nested computed stays untracked", calls == 0 and outerRuns == runsBefore)
	S.set(a, 2)
	check("tracked deps still update through nesting", calls == 1)
end

do
	local a = S.atom(0)
	local evals = 0
	local handles = {}
	for i = 1, 50 do
		local c = S.computed(function()
			evals += 1
			return S.get(a)
		end)
		S.get(c)
		handles[i] = c
	end
	for _, c in handles do
		S.destroy(c)
	end
	evals = 0
	S.set(a, 1)
	local stillWorks = S.get(handles[1]) == 1
	check("destroyed computeds are released from their sources", evals == 1 and stillWorks)
end

do
	local a = S.atom(0)
	local c = S.computed(function()
		return S.get(a)
	end)
	local calls = 0
	local unsubscribe = S.subscribe(c, function()
		calls += 1
	end)
	unsubscribe()
	S.set(a, 1)
	check("unsubscribing a computed stops notifications", calls == 0)
end

do
	local a = S.atom(0)
	local after = false
	local before = reported()
	S.subscribe(a, function()
		error("listener failed")
	end)
	S.subscribe(a, function()
		after = true
	end)
	S.set(a, 1)
	if type(counter) == "function" then
		check("subscriber errors are reported", reported() == before + 1)
	end
	check("a failing subscriber does not block the others", after)
end

do
	local t = { n = 0 }
	local a = S.atom(t)
	local calls = 0
	S.subscribe(a, function()
		calls += 1
	end)
	S.update(a, function(v: { n: number })
		v.n += 1
		return v
	end)
	check("update with a mutated table notifies", calls == 1)
	S.set(a, table.freeze({ n = 5 }))
	local frozen = S.peek(a)
	local callsBefore = calls
	S.set(a, frozen)
	check("setting the same frozen table does not notify", calls == callsBefore)
end

do
	local st = S.store({ hp = 100, mp = 50 })
	local events: { string } = {}
	S.subscribe(st, function(k: string, v: number)
		table.insert(events, k .. "=" .. tostring(v))
	end)
	S.set(st, "hp", 80)
	check("store subscribers receive key and value", events[1] == "hp=80")
	table.clear(events)
	S.batch(function()
		S.set(st, "hp", 70)
		S.set(st, "mp", 40)
		S.set(st, "hp", 60)
	end)
	check("batched store changes report each key once with the final value", #events == 2 and events[1] == "hp=60" and events[2] == "mp=40")
end

do
	local st = S.store({ a = 1, b = 2 })
	local hits = 0
	S.subscribe(st, function()
		hits += 1
	end, "a")
	S.set(st, "b", 3)
	check("keyed store subscription ignores other keys", hits == 0)
	S.set(st, "a", 5)
	check("keyed store subscription fires for its key", hits == 1)
end

do
	local st = S.store({ x = 1 })
	local c = S.computed(function()
		return S.get(st, "x") * 3
	end)
	local seen = 0
	S.subscribe(c, function(v: number)
		seen = v
	end)
	S.set(st, "x", 2)
	check("computed tracks store reads", seen == 6)
end

do
	local a = S.atom(1)
	local b = S.atom(1)
	local c = S.computed(function()
		return S.get(a) + S.get(b)
	end)
	local atomCalls, computedCalls = 0, 0
	S.subscribe(a, function()
		atomCalls += 1
	end)
	S.subscribe(c, function()
		computedCalls += 1
	end)
	S.batch(function()
		S.set(a, 2)
		S.set(a, 3)
		S.set(b, 5)
	end)
	check("batch coalesces atom notifications", atomCalls == 1)
	check("batch coalesces computed notifications", computedCalls == 1 and S.get(c) == 8)
end

do
	local a = S.atom(1)
	local ok, err = pcall(S.batch :: (() -> ()) -> ...any, function()
		S.set(a, 2)
		error("inside batch")
	end)
	check("batch rethrows the original error", not ok and string.find(tostring(err), "inside batch", 1, true) ~= nil)
	check("batch still applies earlier writes", S.peek(a) == 2)
end

do
	local a = S.atom(1)
	local c = S.computed(function()
		if S.get(a) == 2 then
			error("compute failed")
		end
		return S.get(a)
	end)
	S.get(c)
	S.set(a, 2)
	local ok = pcall(function()
		return S.get(c)
	end)
	check("computed errors propagate to the reader", not ok)
	S.set(a, 3)
	check("computed recovers after an error", S.get(c) == 3)
end

do
	local a = S.atom(0)
	local order: { string } = {}
	S.subscribe(a, function(v: number)
		table.insert(order, "first:" .. v)
		if v == 1 then
			S.set(a, 2)
		end
	end)
	S.subscribe(a, function(v: number)
		table.insert(order, "second:" .. v)
	end)
	S.set(a, 1)
	check("writes from inside a subscriber are delivered after the current round", table.concat(order, ",") == "first:1,second:1,first:2,second:2")
end

do
	local st = S.Storage.storage(4)
	st:set("a", 1)
	st:set("b", 2)
	st:set("c", 3)
	st:clearDirty()
	st:remove("a")
	local d = st:dirtyIndices()
	check("Storage.remove marks the moved slot dirty", #d == 1 and d[1] == 1 and st:getByIndex(1) == 3)
	st:clearDirty()
	st:remove("b")
	check("Storage.remove of the last slot leaves no dirty flags", #st:dirtyIndices() == 0 and st.size == 1)
end

do
	local before = { a = 1, b = 2 }
	local after = { b = 3, c = 4 }
	local result = S.diff(before, after)
	check("diff reports added, changed and removed keys", result.added[1] == "c" and result.changed[1] == "b" and result.removed[1] == "a")
	local st = S.store({ list = { 1, 2 } })
	local snap = S.snapshot(st, true)
	check("deep snapshot is frozen and detached", table.isfrozen(snap) and (snap :: any).list ~= S.peek(st, "list"))
end

do
	local made = 0
	local pool = S.Pool.create(function()
		made += 1
		return {}
	end, function(t: {})
		table.clear(t)
	end, 2)
	local x = pool:allocate()
	pool:release(x)
	local y = pool:allocate()
	check("pool reuses released objects", x == y and made == 1)
end

print(string.format("sapphire: %d passed, %d failed", passes, failures))
if failures > 0 then
	error("sapphire tests failed", 0)
end
