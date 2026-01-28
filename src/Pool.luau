--!strict
--!optimize 2

export type Pool<T> = {
	allocate: (self: Pool<T>) -> T,
	release: (self: Pool<T>, x: T) -> (),
}

local DEFAULT_MAX = 64 :: number

@native
local function create<T>(factory: () -> T, reset: (T) -> (), maxSize: number?): Pool<T>
	local cap = maxSize or DEFAULT_MAX
	local stack: { T } = table.create(cap)
	local n = 0

	local function allocate(self: Pool<T>): T
		if n > 0 then
			local x = stack[n]
			stack[n] = nil :: any
			n -= 1
			return x
		end
		return factory()
	end

	local function release(self: Pool<T>, x: T)
		reset(x)
		if n < cap then
			n += 1
			stack[n] = x
		end
	end

	return {
		allocate = allocate,
		release = release,
	}
end

return {
	create = create,
	DEFAULT_MAX = DEFAULT_MAX,
}