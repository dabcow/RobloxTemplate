--!strict

export type System = {
	Name: string,
}

type Hook = (self: any) -> ()

local hooks = { "Init", "Start", "Destroy" }

local Lifecycle = {}
Lifecycle.__index = Lifecycle

local function hook(system: System, name: string): Hook?
	return (system :: any)[name]
end

function Lifecycle.new(systems: { System })
	local names: { [string]: boolean } = {}
	for index, system in systems do
		assert(type(system) == "table", `Registry entry {index} is not a table`)
		assert(type(system.Name) == "string" and #system.Name > 0, `Registry entry {index} needs a Name`)
		assert(names[system.Name] == nil, `Duplicate system: {system.Name}`)
		for _, name in hooks do
			local value = hook(system, name)
			assert(value == nil or type(value) == "function", `{system.Name}.{name} must be a function`)
		end
		names[system.Name] = true
	end

	return setmetatable({
		_systems = table.clone(systems),
		_initialized = {} :: { System },
		_state = "Created",
	}, Lifecycle)
end

function Lifecycle.Destroy(self: Lifecycle)
	if self._state == "Destroyed" then
		return
	end
	self._state = "Destroyed"
	for index = #self._initialized, 1, -1 do
		local system = self._initialized[index]
		local destroy = hook(system, "Destroy")
		if destroy then
			local ok, message = xpcall(function()
				destroy(system)
			end, debug.traceback)
			if not ok then
				warn(`[{system.Name}.Destroy] {message}`)
			end
		end
	end
	table.clear(self._initialized)
end

function Lifecycle.Start(self: Lifecycle)
	assert(self._state == "Created", `Cannot start lifecycle in state {self._state}`)
	self._state = "Starting"
	local phase = "Init"
	local activeName = "unknown"
	local ok, message = xpcall(function()
		for _, system in self._systems do
			activeName = system.Name
			table.insert(self._initialized, system)
			local init = hook(system, "Init")
			if init then
				init(system)
			end
		end
		phase = "Start"
		for _, system in self._systems do
			activeName = system.Name
			local start = hook(system, "Start")
			if start then
				start(system)
			end
		end
	end, debug.traceback)
	if not ok then
		self:Destroy()
		error(`[{activeName}.{phase}] {message}`, 0)
	end
	self._state = "Started"
end

export type Lifecycle = typeof(setmetatable({
	_systems = {} :: { System },
	_initialized = {} :: { System },
	_state = "Created",
}, Lifecycle))

return Lifecycle
