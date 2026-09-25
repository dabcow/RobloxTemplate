local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local task = require("@lune/task")

type Info = {
	Name: string,
	Path: string?,
	Parent: any,
	Mounts: { [string]: any },
}

local Loader = {}

local info: { [any]: Info } = setmetatable({}, { __mode = "k" }) :: any
local files: { [string]: boolean } = {}
local directories: { [string]: boolean } = {}
local modules: { [string]: any } = {}
local loading: { [string]: boolean } = {}
local clock: number? = nil
local realClock = os.clock

local fakeOs = setmetatable({
	clock = function()
		return clock or realClock()
	end,
}, { __index = os })

local nodeMeta = {}

local function newNode(name: string, path: string?, parent: any): any
	local node = setmetatable({}, nodeMeta)
	info[node] = { Name = name, Path = path, Parent = parent, Mounts = {} }
	return node
end

local function scan(directory: string)
	if directories[directory] or files[directory] then
		return
	elseif fs.isFile(directory) then
		files[directory] = true
		return
	elseif not fs.isDir(directory) then
		return
	end
	directories[directory] = true
	for _, name in fs.readDir(directory) do
		local path = `{directory}/{name}`
		if fs.isDir(path) then
			scan(path)
		else
			files[path] = true
		end
	end
end

local function stripExtension(path: string): string
	return (path:gsub("%.luau?$", ""))
end

local function redirect(directory: string): string?
	local projectFile = `{directory}/default.project.json`
	if not files[projectFile] then
		return nil
	end
	local project = serde.decode("json", fs.readFile(projectFile))
	local target = project.tree and project.tree["$path"]
	return if type(target) == "string" then `{directory}/{target}` else nil
end

local function source(path: string): string?
	for _, candidate in { `{path}.luau`, `{path}.lua`, `{path}/init.luau`, `{path}/init.lua` } do
		if files[candidate] then
			return candidate
		end
	end
	if directories[path] then
		local target = redirect(path)
		if target then
			return if files[target] then target else source(stripExtension(target))
		end
	end
	return nil
end

local function child(node: any, name: string): any?
	local data = info[node]
	local mounted = data.Mounts[name]
	if mounted then
		return mounted
	end
	local path = data.Path
	if not path then
		return nil
	end
	local target = `{path}/{name}`
	if not (directories[target] or files[`{target}.luau`] or files[`{target}.lua`]) then
		return nil
	end
	local created = newNode(name, target, node)
	data.Mounts[name] = created
	return created
end

nodeMeta.__index = function(node: any, key: string): any
	local data = info[node]
	if key == "Name" then
		return data.Name
	elseif key == "Parent" then
		return data.Parent
	elseif key == "FindFirstChild" then
		return function(self: any, name: string)
			return child(self, name)
		end
	elseif key == "WaitForChild" or key == "GetService" then
		return function(self: any, name: string)
			local found = child(self, name)
			if not found then
				error(`{name} is not available in tests (looked in {data.Path or data.Name})`, 2)
			end
			return found
		end
	elseif key == "GetFullName" then
		return function()
			return data.Path or data.Name
		end
	end
	local found = child(node, key)
	if not found then
		error(`{key} is not a valid member of {data.Path or data.Name}`, 2)
	end
	return found
end

nodeMeta.__tostring = function(node: any): string
	return info[node].Name
end

local function mount(node: any, tree: { [string]: any })
	for key, subtree in tree do
		if type(subtree) == "table" and key:sub(1, 1) ~= "$" then
			local path = subtree["$path"]
			if type(path) == "string" then
				scan(path)
			end
			local created = newNode(key, if type(path) == "string" then path else nil, node)
			info[node].Mounts[key] = created
			mount(created, subtree)
		end
	end
end

assert(fs.isFile("default.project.json"), "Run tests from the project root")
local project = serde.decode("json", fs.readFile("default.project.json"))
local game = newNode("game", nil, nil)
mount(game, project.tree)
Loader.game = game

function Loader.Require(target: any): any
	if type(target) ~= "table" or not info[target] then
		error(
			"Tests require modules by instance path, such as require(game.ReplicatedStorage.Utils.RateLimit)",
			2
		)
	end
	local data = info[target]
	local file = data.Path and source(data.Path)
	if not file then
		error(`{data.Path or data.Name} is not a module`, 2)
	end
	if modules[file] ~= nil then
		return modules[file]
	end
	if loading[file] then
		error(`Requested module was required recursively: {file}`, 2)
	end
	loading[file] = true
	local chunk = luau.load(fs.readFile(file), {
		debugName = file,
		environment = {
			script = target,
			game = game,
			require = Loader.Require,
			task = task,
			os = fakeOs,
		},
	})
	local ok, result = pcall(chunk)
	loading[file] = nil
	if not ok then
		error(result, 0)
	end
	modules[file] = result
	return result
end

function Loader.SetClock(value: number?)
	clock = value
end

function Loader.Reset()
	table.clear(modules)
	table.clear(loading)
	clock = nil
end

return Loader
