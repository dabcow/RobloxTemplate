local PlayerData = require(game.ReplicatedStorage.Data.PlayerData)

local function data(overrides: { [string]: any }): { [string]: any }
	local result = table.clone(PlayerData.Template :: any)
	result.Receipts = {}
	for key, value in overrides do
		result[key] = value
	end
	return result
end

test("the template is valid", function()
	expect(PlayerData.Validate(PlayerData.Template)).toBe(true)
end)

test("accepts partial data that Reconcile will fill in", function()
	expect(PlayerData.Validate({})).toBe(true)
	expect(PlayerData.Validate({ LastSeenAt = 5 })).toBe(true)
end)

test("rejects bad number values", function()
	expect(PlayerData.Validate(data({ LastSeenAt = -1 }))).toBe(false)
	expect(PlayerData.Validate(data({ LastSeenAt = 1.5 }))).toBe(false)
	expect(PlayerData.Validate(data({ LastSeenAt = 0 / 0 }))).toBe(false)
	expect(PlayerData.Validate(data({ LastSeenAt = math.huge }))).toBe(false)
	expect(PlayerData.Validate(data({ LastSeenAt = "10" }))).toBe(false)
end)

test("rejects unknown schema versions and non-tables", function()
	expect(PlayerData.Validate(data({ SchemaVersion = 2 }))).toBe(false)
	expect(PlayerData.Validate(nil)).toBe(false)
	expect(PlayerData.Validate("data")).toBe(false)
end)

test("rejects malformed receipts", function()
	expect(PlayerData.Validate(data({ Receipts = { abc = 1700000000 } }))).toBe(true)
	expect(PlayerData.Validate(data({ Receipts = "none" }))).toBe(false)
	expect(PlayerData.Validate(data({ Receipts = { [1] = 1700000000 } }))).toBe(false)
	expect(PlayerData.Validate(data({ Receipts = { [""] = 1700000000 } }))).toBe(false)
	expect(PlayerData.Validate(data({ Receipts = { abc = -1 } }))).toBe(false)
end)

test("public fields exist in the template and are attribute-friendly", function()
	for _, field in PlayerData.Public do
		local kind = type((PlayerData.Template :: any)[field])
		expect(kind == "number" or kind == "string" or kind == "boolean").toBe(true)
	end
end)

test("private fields exist in the template", function()
	for field in PlayerData.Private do
		expect((PlayerData.Template :: any)[field] ~= nil).toBe(true)
	end
end)
