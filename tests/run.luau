local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local task = require("@lune/task")
local Loader = require("./Loader")

local function format(value: any, depth: number?): string
	local level = depth or 0
	if type(value) == "string" then
		return string.format("%q", value)
	elseif type(value) ~= "table" then
		return tostring(value)
	elseif level > 3 then
		return "{...}"
	end
	local keys = {}
	for key in value do
		table.insert(keys, key)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	local parts = {}
	for _, key in keys do
		table.insert(parts, `{format(key, level + 1)} = {format(value[key], level + 1)}`)
	end
	return `\{ {table.concat(parts, ", ")} }`
end

local function deepEqual(a: any, b: any): boolean
	if a == b or (a ~= a and b ~= b) then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function expect(actual: any)
	local function fail(message: string)
		error(message, 3)
	end
	return {
		toBe = function(expected: any)
			if not (actual == expected or (actual ~= actual and expected ~= expected)) then
				fail(`expected {format(expected)}, got {format(actual)}`)
			end
		end,
		toEqual = function(expected: any)
			if not deepEqual(actual, expected) then
				fail(`expected {format(expected)}, got {format(actual)}`)
			end
		end,
		toBeNil = function()
			if actual ~= nil then
				fail(`expected nil, got {format(actual)}`)
			end
		end,
		toThrow = function(pattern: string?)
			local ok, message = pcall(actual)
			if ok then
				fail("expected the function to throw")
			elseif pattern and not tostring(message):find(pattern, 1, true) then
				fail(`expected an error containing {format(pattern)}, got {format(tostring(message))}`)
			end
		end,
	}
end

local files = {}
for _, name in fs.readDir("tests") do
	if name:match("%.spec%.luau$") then
		table.insert(files, name)
	end
end
table.sort(files)

local passed, failed = 0, 0
for _, name in files do
	Loader.Reset()
	local path = `tests/{name}`
	local cases: { { Name: string, Run: () -> () } } = {}
	local chunk = luau.load(fs.readFile(path), {
		debugName = path,
		environment = {
			test = function(caseName: string, run: () -> ())
				table.insert(cases, { Name = caseName, Run = run })
			end,
			expect = expect,
			game = Loader.game,
			require = Loader.Require,
			setClock = Loader.SetClock,
			task = task,
		},
	})
	local loaded, loadError = pcall(chunk)
	if not loaded then
		failed += 1
		print(`FAIL  {name}: {loadError}`)
		continue
	end
	for _, case in cases do
		Loader.SetClock(nil)
		local ok, message = pcall(case.Run)
		if ok then
			passed += 1
			print(`PASS  {name} > {case.Name}`)
		else
			failed += 1
			print(`FAIL  {name} > {case.Name}\n      {message}`)
		end
	end
end

print(`\n{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
