--!strict
--!optimize 2

local scopeStack: { any } = {}

local function pushScope(x: any)
	table.insert(scopeStack, x)
end

local function popScope()
	table.remove(scopeStack)
end

local function getScope(): any?
	return scopeStack[#scopeStack]
end

local function untrack<T>(fn: () -> T): T
	local prev = scopeStack[#scopeStack]
	table.remove(scopeStack)
	local ok, result = pcall(fn)
	if prev then
		table.insert(scopeStack, prev)
	end
	if not ok then
		error(tostring(result), 2)
	end
	return result :: T
end

return {
	pushScope = pushScope,
	popScope = popScope,
	getScope = getScope,
	untrack = untrack,
}