--!strict

local ComponentService = { Name = "ComponentService" }
local factories: { () -> any } = {}
local components: { any } = {}

function ComponentService.Start(_self: any)
	for _, create in factories do
		table.insert(components, create())
	end
end

function ComponentService.Destroy(_self: any)
	for index = #components, 1, -1 do
		components[index]:Destroy()
	end
	table.clear(components)
end

return ComponentService
