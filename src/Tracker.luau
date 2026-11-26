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
	local saved = scopeStack
	scopeStack = {}
	local ok, result = pcall(fn)
	scopeStack = saved
	if not ok then
		error(result, 0)
	end
	return result
end

return {
	pushScope = pushScope,
	popScope = popScope,
	getScope = getScope,
	untrack = untrack,
}
