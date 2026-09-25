local Lifecycle = require(game.ReplicatedStorage.Lifecycle)

local function system(name: string, log: { string }, options: { [string]: any }?)
	local settings = options or {}
	return {
		Name = name,
		Init = function()
			table.insert(log, `{name}.Init`)
			if settings.FailInit then
				error("init failed")
			end
		end,
		Start = function()
			table.insert(log, `{name}.Start`)
			if settings.FailStart then
				error("start failed")
			end
		end,
		Destroy = function()
			table.insert(log, `{name}.Destroy`)
		end,
	}
end

test("runs every Init before any Start, in registry order", function()
	local log = {}
	Lifecycle.new({ system("A", log), system("B", log) }):Start()
	expect(log).toEqual({ "A.Init", "B.Init", "A.Start", "B.Start" })
end)

test("destroys initialised systems in reverse order", function()
	local log = {}
	local runtime = Lifecycle.new({ system("A", log), system("B", log) })
	runtime:Start()
	table.clear(log)
	runtime:Destroy()
	runtime:Destroy()
	expect(log).toEqual({ "B.Destroy", "A.Destroy" })
end)

test("a failing Start destroys everything and names the system", function()
	local log = {}
	local runtime =
		Lifecycle.new({ system("A", log), system("B", log, { FailStart = true }), system("C", log) })
	expect(function()
		runtime:Start()
	end).toThrow("[B.Start]")
	expect(log).toEqual({
		"A.Init",
		"B.Init",
		"C.Init",
		"A.Start",
		"B.Start",
		"C.Destroy",
		"B.Destroy",
		"A.Destroy",
	})
end)

test("a failing Init only destroys systems that began Init", function()
	local log = {}
	local runtime =
		Lifecycle.new({ system("A", log), system("B", log, { FailInit = true }), system("C", log) })
	expect(function()
		runtime:Start()
	end).toThrow("[B.Init]")
	expect(log).toEqual({ "A.Init", "B.Init", "B.Destroy", "A.Destroy" })
end)

test("systems may omit hooks", function()
	Lifecycle.new({ { Name = "Empty" } }):Start()
end)

test("rejects duplicate names, missing names and non-function hooks", function()
	expect(function()
		Lifecycle.new({ { Name = "A" }, { Name = "A" } })
	end).toThrow("Duplicate system: A")
	expect(function()
		Lifecycle.new({ {} :: any })
	end).toThrow("needs a Name")
	expect(function()
		Lifecycle.new({ { Name = "A", Start = true } :: any })
	end).toThrow("A.Start must be a function")
end)

test("cannot start twice", function()
	local runtime = Lifecycle.new({})
	runtime:Start()
	expect(function()
		runtime:Start()
	end).toThrow("Cannot start lifecycle")
end)
