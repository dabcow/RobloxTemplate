-- Links graphify's Roblox require placeholders to real files using Rojo's sourcemap, and adds
-- cross-file call edges for methods called through a required module.
-- Usage: lune run scripts/graph/resolve.luau <graph.json> <sourcemap.json>

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

type Instance = {
	Name: string,
	File: string?,
	Parent: Instance?,
	Children: { [string]: Instance },
}

local graphPath, sourcemapPath = process.args[1], process.args[2]
assert(
	graphPath and sourcemapPath,
	"usage: lune run scripts/graph/resolve.luau <graph.json> <sourcemap.json>"
)

local rawGraph = fs.readFile(graphPath)
local graph = serde.decode("json", rawGraph)
local sourcemap = serde.decode("json", fs.readFile(sourcemapPath))

local fileInstances: { [string]: Instance } = {}

local function build(entry: any, parent: Instance?): Instance
	local file = nil
	for _, path in entry.filePaths or {} do
		local normalized = path:gsub("\\", "/")
		if normalized:match("%.luau?$") then
			file = normalized
		end
	end
	local instance: Instance = { Name = entry.name, File = file, Parent = parent, Children = {} }
	if file then
		fileInstances[file] = instance
	end
	for _, child in entry.children or {} do
		instance.Children[child.name] = build(child, instance)
	end
	return instance
end

local game = build(sourcemap, nil)

local nodesById: { [string]: any } = {}
local fileNodes: { [string]: string } = {}
local callables: { [string]: { any } } = {}
for _, node in graph.nodes do
	nodesById[node.id] = node
	local file = node.source_file
	if type(file) == "string" and file:match("%.luau?$") then
		if node._callable then
			callables[file] = callables[file] or {}
			table.insert(callables[file], node)
		elseif node.source_location == "L1" then
			fileNodes[file] = node.id
		end
	end
end

local function split(text: string): { string }
	local lines = {}
	for line in (text .. "\n"):gmatch("(.-)\r?\n") do
		table.insert(lines, line)
	end
	return lines
end

local function balanced(text: string, open: number): (string?, number?)
	local depth = 0
	for index = open, #text do
		local char = text:sub(index, index)
		if char == "(" then
			depth += 1
		elseif char == ")" then
			depth -= 1
			if depth == 0 then
				return text:sub(open + 1, index - 1), index
			end
		end
	end
	return nil, nil
end

local function resolvePath(expression: string, script: Instance, locals: { [string]: Instance }): Instance?
	local rest = expression:gsub("::.*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
	local base, remainder = rest:match("^([%a_][%w_]*)(.*)$")
	if not base then
		return nil
	end
	local current: Instance?
	if base == "script" then
		current = script
	elseif base == "game" then
		current = game
	else
		current = locals[base]
	end
	while current and remainder ~= "" do
		local name, after = remainder:match('^:%s*[%a]+%s*%(%s*"([^"]+)"[^)]*%)(.*)$')
		if not name then
			name, after = remainder:match('^%[%s*"([^"]+)"%s*%](.*)$')
		end
		if not name then
			name, after = remainder:match("^%.([%a_][%w_]*)(.*)$")
		end
		if not name then
			return nil
		end
		if name == "Parent" then
			current = current.Parent
		else
			current = current.Children[name]
		end
		remainder = after
	end
	return current
end

local function functionRanges(file: string, lines: { string }): { { Node: any, First: number, Last: number } }
	local ranges = {}
	for _, node in callables[file] or {} do
		local first = tonumber(tostring(node.source_location):match("%d+"))
		if first and lines[first] and lines[first]:match("^[%a]") then
			for last = first + 1, #lines do
				if lines[last]:match("^end") then
					table.insert(ranges, { Node = node, First = first, Last = last })
					break
				end
			end
		end
	end
	return ranges
end

local linksByKey: { [string]: boolean } = {}
for _, link in graph.links do
	linksByKey[`{link.source}|{link.target}|{link.relation}`] = true
end

local function addLink(link: { [string]: any })
	local key = `{link.source}|{link.target}|{link.relation}`
	if not linksByKey[key] then
		linksByKey[key] = true
		table.insert(graph.links, link)
	end
end

local function externalNode(instance: Instance): string
	local names = {}
	local current: Instance? = instance
	while current and current ~= game do
		table.insert(names, 1, current.Name)
		current = current.Parent
	end
	local label = table.concat(names, ".")
	local id = "roblox_" .. label:lower():gsub("[^%w]+", "_")
	if not nodesById[id] then
		local node = {
			id = id,
			label = label,
			type = "external",
			external = true,
			file_type = "concept",
			source_file = "",
			norm_label = label:lower(),
		}
		nodesById[id] = node
		table.insert(graph.nodes, node)
	end
	return id
end

local resolvedImports, addedCalls, unresolved = 0, 0, {}

for file, fileNode in fileNodes do
	if not fs.isFile(file) then
		continue
	end
	local script: Instance = fileInstances[file] or { Name = "script", Children = {} }
	local lines = split(fs.readFile(file))
	local ranges = functionRanges(file, lines)
	local locals: { [string]: Instance } = {}
	local modules: { [string]: string } = {}

	for lineNumber, line in lines do
		local service, serviceName =
			line:match('^%s*local%s+([%a_][%w_]*)%s*=%s*game:GetService%(%s*"([^"]+)"%s*%)')
		if service then
			locals[service] = game.Children[serviceName]
		end
		local start = line:find("require%s*%(")
		if start then
			local inner = balanced(line, line:find("%(", start) :: number)
			if inner and inner:match("^%s*[\"']") then
				continue
			end
			local target = inner and resolvePath(inner, script, locals)
			local targetId = target and target.File and fileNodes[target.File]
			if target and not targetId then
				targetId = externalNode(target)
			end
			if targetId then
				resolvedImports += 1
				local location = tostring(lineNumber)
				local fixed = false
				for _, link in graph.links do
					if
						link.source == fileNode
						and link.relation == "imports"
						and tostring(link.source_location) == location
					then
						link.target = targetId
						link._origin = "roblox-sourcemap"
						fixed = true
					end
				end
				if not fixed then
					addLink({
						source = fileNode,
						target = targetId,
						relation = "imports",
						confidence = "EXTRACTED",
						confidence_score = 1,
						context = "import",
						source_file = file,
						source_location = location,
						weight = 1,
						_origin = "roblox-sourcemap",
					})
				end
				local alias = line:match("^%s*local%s+([%a_][%w_]*)%s*=%s*require")
				if alias and target.File and fileNodes[target.File] then
					modules[alias] = target.File
				end
			else
				table.insert(unresolved, `{file}:{lineNumber}`)
			end
		else
			local name, expression = line:match("^%s*local%s+([%a_][%w_]*)%s*=%s*(.+)$")
			if name and not expression:find("%(%s*function") then
				local instance = resolvePath(expression, script, locals)
				if instance then
					locals[name] = instance
				end
			end
		end

		for alias, method in line:gmatch("([%a_][%w_]*)[.:]([%a_][%w_]*)%s*%(") do
			local targetFile = modules[alias]
			if targetFile then
				for _, candidate in callables[targetFile] or {} do
					local label = tostring(candidate.label)
					if label:match("[.:]" .. method .. "%(%)$") then
						local source = fileNode
						for _, range in ranges do
							if lineNumber >= range.First and lineNumber <= range.Last then
								source = range.Node.id
							end
						end
						addedCalls += 1
						addLink({
							source = source,
							target = candidate.id,
							relation = "calls",
							confidence = "INFERRED",
							confidence_score = 0.9,
							context = "call",
							source_file = file,
							source_location = `L{lineNumber}`,
							weight = 1,
							_origin = "roblox-sourcemap",
						})
					end
				end
			end
		end
	end
end

local used: { [string]: boolean } = {}
for _, link in graph.links do
	used[link.source] = true
	used[link.target] = true
end
local kept = {}
for _, node in graph.nodes do
	if node.type ~= "external" or used[node.id] then
		table.insert(kept, node)
	end
end
graph.nodes = kept

local encoded = serde.encode("json", graph, false)
for key in rawGraph:gmatch('"([%w_]+)"%s*:%s*%[%s*%]') do
	encoded = encoded:gsub('"' .. key .. '":{}', '"' .. key .. '":[]')
end
fs.writeFile(graphPath, encoded)

print(`Resolved {resolvedImports} Roblox requires, added {addedCalls} cross-file calls.`)
if #unresolved > 0 then
	print(`Unresolved requires: {table.concat(unresolved, ", ")}`)
end
