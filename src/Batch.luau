--!strict
--!optimize 2

local Report = require "./Report"

type Job = () -> ()

local batchDepth = 0
local flushing = false
local jobs: { Job } = {}
local jobKeys: { any } = {}
local queued: { [any]: boolean } = {}

local function flush()
	if flushing or batchDepth > 0 then
		return
	end
	flushing = true
	local i = 1
	while i <= #jobs do
		local job = jobs[i]
		queued[jobKeys[i]] = nil
		local ok, err = xpcall(job :: () -> ...any, Report.traceback)
		if not ok then
			Report.report(err)
		end
		i += 1
	end
	table.clear(jobs)
	table.clear(jobKeys)
	flushing = false
end

local function enqueue(key: any, job: Job)
	if queued[key] then
		return
	end
	queued[key] = true
	table.insert(jobs, job)
	table.insert(jobKeys, key)
end

local function begin()
	batchDepth += 1
end

local function finish()
	batchDepth -= 1
	if batchDepth <= 0 then
		batchDepth = 0
		flush()
	end
end

local function isBatching(): boolean
	return batchDepth > 0 or flushing
end

local function batch(fn: () -> ())
	begin()
	local ok, err = pcall(fn :: () -> ...any)
	finish()
	if not ok then
		error(err, 0)
	end
end

return {
	batch = batch,
	begin = begin,
	finish = finish,
	enqueue = enqueue,
	isBatching = isBatching,
}
