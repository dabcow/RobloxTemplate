--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

if not game:IsLoaded() then
	game.Loaded:Wait()
end
for _, child in StarterPlayer:WaitForChild("StarterPlayerScripts"):GetChildren() do
	script.Parent:WaitForChild(child.Name)
end

local Lifecycle = require(ReplicatedStorage:WaitForChild("Lifecycle"))
local controllers = require(script.Parent.Registry)
local runtime = Lifecycle.new(controllers)

script.Destroying:Connect(function()
	runtime:Destroy()
end)

runtime:Start()
script:SetAttribute("Ready", true)
