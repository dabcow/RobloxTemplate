test("loads Wally packages through their link modules", function()
	local Signal = require(game.ReplicatedStorage.Packages.Signal)
	local signal = Signal.new()
	local received = nil
	signal:Connect(function(value)
		received = value
	end)
	signal:Fire(42)
	expect(received).toBe(42)
end)

test("returns the same module table for repeated requires", function()
	local first = require(game.ReplicatedStorage.Lifecycle)
	local second = require(game:GetService("ReplicatedStorage"):WaitForChild("Lifecycle"))
	expect(first).toBe(second)
end)

test("explains when a module uses a service tests can't provide", function()
	expect(function()
		return game:GetService("Players")
	end).toThrow("not available in tests")
	expect(function()
		return game.ReplicatedStorage.DoesNotExist
	end).toThrow("is not a valid member")
end)
