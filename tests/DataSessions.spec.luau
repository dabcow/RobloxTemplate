local DataSessions = require(game.ServerScriptService.Data.DataSessions)
local PlayerData = require(game.ReplicatedStorage.Data.PlayerData)

local function signal()
	local callbacks = {}
	return {
		Connect = function(_self, callback)
			table.insert(callbacks, callback)
		end,
		Fire = function()
			for _, callback in callbacks do
				callback()
			end
		end,
	}
end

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

local function profile(data: { [string]: any })
	local active = true
	local result
	result = {
		Data = data,
		LastSavedData = copy(data),
		Saves = 0,
		UserIds = {},
		OnSave = signal(),
		OnSessionEnd = signal(),
		IsActive = function()
			return active
		end,
		AddUserId = function(_self, userId)
			table.insert(result.UserIds, userId)
		end,
		Reconcile = function()
			for key, value in PlayerData.Template :: any do
				if result.Data[key] == nil then
					result.Data[key] = copy(value)
				end
			end
		end,
		Save = function()
			result.Saves += 1
			result.OnSave.Fire()
			result.LastSavedData = copy(result.Data)
		end,
		EndSession = function()
			if active then
				active = false
				result.OnSessionEnd.Fire()
			end
		end,
	}
	return result
end

local function store(profiles: { [string]: any })
	return {
		Keys = {},
		StartSessionAsync = function(self, key)
			table.insert(self.Keys, key)
			return profiles[key]
		end,
	}
end

local function player(userId: number)
	local result = { UserId = userId, Attributes = {}, Present = true, Kicked = nil :: string? }
	function result:SetAttribute(name, value)
		self.Attributes[name] = value
	end
	function result:Kick(message)
		self.Kicked = message
		self.Present = false
	end
	return result
end

local function isPresent(target)
	return target.Present
end

test("loads, reconciles and tags valid data", function()
	local saved = profile({ LastSeenAt = 7 })
	local sessions = DataSessions.new(store({ Player_1 = saved }), isPresent)
	local target = player(1)
	sessions:Load(target)
	local data = sessions:GetData(target)
	expect(data and data.LastSeenAt).toBe(7)
	expect(data and data.SchemaVersion).toBe(1)
	expect(saved.UserIds).toEqual({ 1 })
	expect(target.Attributes.DataLoaded).toBe(true)
	expect(target.Kicked).toBeNil()
end)

test("refuses invalid data without resetting it", function()
	local saved = profile({ LastSeenAt = -50 })
	local sessions = DataSessions.new(store({ Player_1 = saved }), isPresent)
	local target = player(1)
	sessions:Load(target)
	expect(sessions:GetData(target)).toBeNil()
	expect(saved.Data.LastSeenAt).toBe(-50)
	expect(saved.IsActive()).toBe(false)
	expect(target.Kicked ~= nil).toBe(true)
end)

test("kicks the player when the session can't start", function()
	local sessions = DataSessions.new(store({}), isPresent)
	local target = player(1)
	sessions:Load(target)
	expect(sessions:GetData(target)).toBeNil()
	expect(target.Kicked ~= nil).toBe(true)
end)

test("ends the session if the player left during loading", function()
	local saved = profile({})
	local target = player(1)
	local leavingStore = {
		StartSessionAsync = function()
			target.Present = false
			return saved
		end,
	}
	local sessions = DataSessions.new(leavingStore, isPresent)
	sessions:Load(target)
	expect(sessions:GetData(target)).toBeNil()
	expect(saved.IsActive()).toBe(false)
	expect(target.Kicked).toBeNil()
end)

test("releasing ends the session and clears the data", function()
	local saved = profile({})
	local sessions = DataSessions.new(store({ Player_1 = saved }), isPresent)
	local target = player(1)
	sessions:Load(target)
	sessions:Release(target)
	expect(sessions:GetData(target)).toBeNil()
	expect(saved.IsActive()).toBe(false)
	expect(target.Attributes.DataLoaded).toBe(false)
end)

test("a session ended elsewhere kicks the player", function()
	local saved = profile({})
	local sessions = DataSessions.new(store({ Player_1 = saved }), isPresent)
	local target = player(1)
	sessions:Load(target)
	saved.EndSession()
	expect(sessions:GetData(target)).toBeNil()
	expect(target.Kicked ~= nil).toBe(true)
end)

test("saving stamps LastSeenAt and WaitForSave confirms saved data", function()
	local saved = profile({})
	local sessions = DataSessions.new(store({ Player_1 = saved }), isPresent)
	local target = player(1)
	sessions:Load(target)
	local data = sessions:GetData(target)
	assert(data, "data should load")
	data.Receipts.abc = 1
	local confirmed = sessions:WaitForSave(target, function(snapshot)
		return type(snapshot.Receipts) == "table" and snapshot.Receipts.abc ~= nil
	end)
	expect(confirmed).toBe(true)
	expect(saved.Saves).toBe(1)
	expect(data.LastSeenAt > 0).toBe(true)
end)

test("nothing loads after Destroy", function()
	local saved = profile({})
	local sessions = DataSessions.new(store({ Player_1 = saved }), isPresent)
	sessions:Destroy()
	local target = player(1)
	sessions:Load(target)
	expect(sessions:GetData(target)).toBeNil()
end)
