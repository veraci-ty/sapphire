--!strict
--!optimize 2

local function traceback(err: any): string
	return debug.traceback(tostring(err), 2)
end

local function report(err: any)
	task.spawn(error, err, 0)
end

return {
	traceback = traceback,
	report = report,
}
