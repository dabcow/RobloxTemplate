local Replication = require(game.ServerScriptService.Data.Replication)

local function sorted(changes: { any }): { any }
	table.sort(changes, function(a, b)
		return a.Key < b.Key
	end)
	return changes
end

test("snapshots copy data and leave out private fields", function()
	local replication = Replication.new({ Secret = true })
	local data = { Count = 5, Secret = "hidden", Inventory = { Sword = 1 } }
	local snapshot = replication:Snapshot("player", data)
	expect(snapshot).toEqual({ Count = 5, Inventory = { Sword = 1 } })
	data.Inventory.Sword = 2
	expect(snapshot.Inventory.Sword).toBe(1)
end)

test("reports nothing when nothing changed", function()
	local replication = Replication.new({})
	local data = { Count = 5, Inventory = { Sword = 1 }, Ratio = 0 / 0 }
	replication:Snapshot("player", data)
	expect(replication:Diff("player", data)).toEqual({})
end)

test("reports top-level keys whose values changed, including nested edits", function()
	local replication = Replication.new({})
	local data = { Count = 5, Level = 1, Inventory = { Sword = 1 } }
	replication:Snapshot("player", data)
	data.Count = 10
	data.Inventory.Shield = 1
	expect(sorted(replication:Diff("player", data))).toEqual({
		{ Key = "Count", Value = 10 },
		{ Key = "Inventory", Value = { Sword = 1, Shield = 1 } },
	})
	expect(replication:Diff("player", data)).toEqual({})
end)

test("reports removed keys as nil", function()
	local replication = Replication.new({})
	local data: { [string]: any } = { Count = 5, Boost = 2 }
	replication:Snapshot("player", data)
	data.Boost = nil
	local changes = replication:Diff("player", data)
	expect(#changes).toBe(1)
	expect(changes[1].Key).toBe("Boost")
	expect(changes[1].Value).toBeNil()
end)

test("never reports private fields", function()
	local replication = Replication.new({ Secret = true })
	local data = { Count = 5, Secret = 1 }
	replication:Snapshot("player", data)
	data.Secret = 2
	expect(replication:Diff("player", data)).toEqual({})
end)

test("sent values are copies the caller can't mutate", function()
	local replication = Replication.new({})
	local data = { Inventory = { Sword = 1 } }
	replication:Snapshot("player", data)
	data.Inventory.Sword = 2
	local changes = replication:Diff("player", data)
	changes[1].Value.Sword = 99
	expect(replication:Diff("player", data)).toEqual({})
end)

test("ignores players without a snapshot and forgets removed ones", function()
	local replication = Replication.new({})
	local data = { Count = 5 }
	expect(replication:IsTracking("player")).toBe(false)
	expect(replication:Diff("player", data)).toEqual({})
	replication:Snapshot("player", data)
	expect(replication:IsTracking("player")).toBe(true)
	replication:Remove("player")
	data.Count = 6
	expect(replication:Diff("player", data)).toEqual({})
end)
