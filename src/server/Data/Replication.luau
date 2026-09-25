--!strict

export type Change = {
	Key: string,
	Value: any,
}

local Replication = {}
Replication.__index = Replication

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value do
		result[key] = copy(item)
	end
	return result
end

local function equal(a: any, b: any): boolean
	if a == b or (a ~= a and b ~= b) then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, item in a do
		if not equal(item, b[key]) then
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

function Replication.new(private: { [string]: boolean })
	return setmetatable({
		_private = private,
		_sent = {} :: { [any]: { [string]: any } },
	}, Replication)
end

function Replication.Snapshot(self: Replication, key: any, data: { [string]: any }): { [string]: any }
	local view = {}
	for field, value in data do
		if not self._private[field] then
			view[field] = copy(value)
		end
	end
	self._sent[key] = view
	return copy(view)
end

function Replication.Diff(self: Replication, key: any, data: { [string]: any }): { Change }
	local changes: { Change } = {}
	local view = self._sent[key]
	if not view then
		return changes
	end
	for field, value in data do
		if not self._private[field] and not equal(view[field], value) then
			view[field] = copy(value)
			table.insert(changes, { Key = field, Value = copy(value) })
		end
	end
	for field in view do
		if data[field] == nil or self._private[field] then
			view[field] = nil
			table.insert(changes, { Key = field, Value = nil })
		end
	end
	return changes
end

function Replication.IsTracking(self: Replication, key: any): boolean
	return self._sent[key] ~= nil
end

function Replication.Remove(self: Replication, key: any)
	self._sent[key] = nil
end

export type Replication = typeof(Replication.new({}))

return Replication
