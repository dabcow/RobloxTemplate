--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Packets = require(ReplicatedStorage.Packets)
local PlayerData = require(ReplicatedStorage.Data.PlayerData)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)

local DataController = {
	Name = "DataController",
	Changed = Signal.new() :: Signal.Signal<(string, any, any)>,
}
local data: { [string]: any }? = nil
local trove = Trove.new()

local function freeze(value: any): any
	if type(value) == "table" and not table.isfrozen(value) then
		for _, item in value do
			freeze(item)
		end
		table.freeze(value)
	end
	return value
end

local function onLoaded(snapshot: any)
	if type(snapshot) ~= "table" then
		return
	end
	local previous: { [string]: any } = data or {}
	local current = freeze(snapshot)
	data = current
	for key, value in current do
		if previous[key] ~= value then
			DataController.Changed:Fire(key, value, previous[key])
		end
	end
	for key, value in previous do
		if current[key] == nil then
			DataController.Changed:Fire(key, nil, value)
		end
	end
end

local function onChanged(key: string, value: any)
	local current = data
	if not current then
		return
	end
	local previous = current[key]
	local nextData = table.clone(current)
	nextData[key] = freeze(value)
	data = table.freeze(nextData)
	DataController.Changed:Fire(key, nextData[key], previous)
end

function DataController.GetData(_self: any): PlayerData.Data?
	return data :: any
end

function DataController.Observe(
	_self: any,
	key: string,
	callback: (value: any, previous: any) -> ()
): () -> ()
	local connection = DataController.Changed:Connect(function(changedKey: string, value: any, previous: any)
		if changedKey == key then
			callback(value, previous)
		end
	end)
	local current = data
	if current then
		callback(current[key], nil)
	end
	return function()
		connection:Disconnect()
	end
end

function DataController.Start(_self: any)
	trove:Add(Packets.PlayerDataLoaded.OnClientEvent:Connect(onLoaded))
	trove:Add(Packets.PlayerDataChanged.OnClientEvent:Connect(onChanged))
	Packets.PlayerDataReady:Fire()
end

function DataController.Destroy(_self: any)
	trove:Clean()
end

return DataController
