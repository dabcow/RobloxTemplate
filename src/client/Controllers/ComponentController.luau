--!strict

local ComponentController = { Name = "ComponentController" }
local factories: { () -> any } = {
	require(script.Parent.Parent.Components.Spinner),
}
local components: { any } = {}

function ComponentController.Start(_self: any)
	for _, create in factories do
		table.insert(components, create())
	end
end

function ComponentController.Destroy(_self: any)
	for index = #components, 1, -1 do
		components[index]:Destroy()
	end
	table.clear(components)
end

return ComponentController
