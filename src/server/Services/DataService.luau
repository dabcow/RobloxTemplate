--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Packets = require(ReplicatedStorage.Packets)
local PlayerData = require(ReplicatedStorage.Data.PlayerData)
local ProfileStore = require(ServerScriptService.ServerPackages.ProfileStore)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)
local DataSessions = require(script.Parent.Parent.Data.DataSessions)
local Replication = require(script.Parent.Parent.Data.Replication)

local replicationInterval = 0.1

local DataService = {
	Name = "DataService",
	PlayerLoaded = Signal.new() :: Signal.Signal<(Player, PlayerData.Data)>,
	PlayerReleasing = Signal.new() :: Signal.Signal<(Player, PlayerData.Data)>,
}
local sessions: DataSessions.DataSessions? = nil
local replication = Replication.new(PlayerData.Private)
local trove = Trove.new()
local ready: { [Player]: boolean } = {}
local warnedAttributes: { [string]: boolean } = {}
local stopped = false
local warnedMock = false

local function setAttributes(player: Player, data: PlayerData.Data)
	for _, field in PlayerData.Public do
		local value = (data :: any)[field]
		local kind = type(value)
		if kind == "number" or kind == "string" or kind == "boolean" or kind == "nil" then
			if player:GetAttribute(field) ~= value then
				player:SetAttribute(field, value)
			end
		elseif not warnedAttributes[field] then
			warnedAttributes[field] = true
			warn(
				`[DataService] PlayerData.Public field {field} is a {kind}; only numbers, strings and booleans can be attributes`
			)
		end
	end
end

local function replicate(player: Player)
	local data = DataService:GetData(player)
	if not data then
		return
	end
	setAttributes(player, data)
	for _, change in replication:Diff(player, data :: any) do
		Packets.PlayerDataChanged:FireClient(player, change.Key, change.Value)
	end
end

local function sendSnapshot(player: Player)
	local data = DataService:GetData(player)
	if data and ready[player] then
		Packets.PlayerDataLoaded:FireClient(player, replication:Snapshot(player, data :: any))
	end
end

function DataService.Init(_self: any)
	local storeName = if RunService:IsStudio() then "PlayerData_Studio" else "PlayerData"
	local store = ProfileStore.New(storeName, PlayerData.Template)
	sessions = DataSessions.new(store :: any, function(player)
		return player.Parent == Players
	end)
end

local function load(player: Player)
	player:SetAttribute("DataLoaded", false)
	while ProfileStore.DataStoreState == "NotReady" and not stopped and player.Parent == Players do
		task.wait()
	end
	if stopped or player.Parent ~= Players then
		return
	end
	if ProfileStore.DataStoreState ~= "Access" and not warnedMock then
		warnedMock = true
		warn(
			`[DataService] DataStores unavailable ({ProfileStore.DataStoreState}); using mock data that resets when Play stops. Enable Studio Access to API Services to test saving.`
		)
	end
	local activeSessions = sessions
	if not activeSessions then
		return
	end
	activeSessions:Load(player)
	local data = activeSessions:GetData(player)
	if data then
		setAttributes(player, data)
		sendSnapshot(player)
		DataService.PlayerLoaded:Fire(player, data)
	end
end

function DataService.GetData(_self: any, player: Player): PlayerData.Data?
	local activeSessions = sessions
	return if activeSessions then activeSessions:GetData(player) else nil
end

function DataService.Update(_self: any, player: Player, change: (data: PlayerData.Data) -> ()): boolean
	local data = DataService:GetData(player)
	if not data then
		return false
	end
	change(data)
	replicate(player)
	return true
end

function DataService.Start(_self: any)
	trove:Connect(Players.PlayerAdded, load)
	trove:Connect(Players.PlayerRemoving, function(player: Player)
		ready[player] = nil
		replication:Remove(player)
		local activeSessions = sessions
		if not activeSessions then
			return
		end
		local data = activeSessions:GetData(player)
		if data then
			DataService.PlayerReleasing:Fire(player, data)
		end
		activeSessions:Release(player)
	end)
	trove:Add(Packets.PlayerDataReady.OnServerEvent:Connect(function(player: Player)
		if player.Parent == Players then
			ready[player] = true
			sendSnapshot(player)
		end
	end))
	local elapsed = 0
	trove:Connect(RunService.Heartbeat, function(deltaTime: number)
		elapsed += deltaTime
		if elapsed < replicationInterval then
			return
		end
		elapsed = 0
		for _, player in Players:GetPlayers() do
			replicate(player)
		end
	end)
	for _, player in Players:GetPlayers() do
		task.defer(load, player)
	end
end

function DataService.RequestSave(_self: any, player: Player): boolean
	local activeSessions = sessions
	return if activeSessions then activeSessions:RequestSave(player) else false
end

function DataService.WaitForSave(_self: any, player: Player, saved: (any) -> boolean): boolean
	local activeSessions = sessions
	return if activeSessions then activeSessions:WaitForSave(player, saved) else false
end

function DataService.AdjustCash(_self: any, player: Player, amount: number): boolean
	if amount ~= amount or math.abs(amount) == math.huge or amount % 1 ~= 0 then
		return false
	end
	local data = DataService:GetData(player)
	if not data then
		return false
	end
	local nextBalance = data.Cash + amount
	if nextBalance < 0 or nextBalance > 9007199254740991 then
		return false
	end
	return DataService:Update(player, function(current)
		current.Cash = nextBalance
	end)
end

function DataService.Destroy(_self: any)
	stopped = true
	trove:Clean()
	local activeSessions = sessions
	if activeSessions then
		for _, player in Players:GetPlayers() do
			local data = activeSessions:GetData(player)
			if data then
				DataService.PlayerReleasing:Fire(player, data)
			end
		end
		activeSessions:Destroy()
	end
end

return DataService
