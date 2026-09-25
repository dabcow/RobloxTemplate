--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Types = require(script.Types)

local modules: { [string]: Types.ScreenModule } = {}

local missingWarningDelay = 15

type Bound = {
	Gui: ScreenGui,
	Screen: Types.Screen,
}

local UIController = { Name = "UIController" }
local bound: { [string]: Bound } = {}
local opened: { [string]: boolean } = {}
local trove = Trove.new()

local context: Types.Context = {
	Open = function(name: string)
		UIController:Open(name)
	end,
	Close = function(name: string)
		UIController:Close(name)
	end,
}

local function unbind(name: string)
	local current = bound[name]
	if not current then
		return
	end
	bound[name] = nil
	opened[name] = nil
	current.Screen:Destroy()
end

local function bind(name: string, gui: ScreenGui)
	local module = modules[name]
	local current = bound[name]
	if not module or (current and current.Gui == gui) then
		return
	end
	unbind(name)
	local screen = module.new(context, gui)
	bound[name] = { Gui = gui, Screen = screen }
	if screen.StartsOpen then
		UIController:Open(name)
	else
		screen:Close()
	end
end

local function watch(playerGui: Instance)
	trove:Connect(playerGui.ChildAdded, function(child: Instance)
		if child:IsA("ScreenGui") then
			bind(child.Name, child)
		end
	end)
	trove:Connect(playerGui.ChildRemoved, function(child: Instance)
		local current = bound[child.Name]
		if current and current.Gui == child then
			unbind(child.Name)
		end
	end)
	for name in modules do
		local gui = playerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") then
			bind(name, gui)
		end
	end
end

function UIController.Open(_self: any, name: string)
	local current = bound[name]
	if not current or opened[name] then
		return
	end
	if current.Screen.Modal then
		for otherName in opened do
			local other = bound[otherName]
			if other and other.Screen.Modal then
				UIController:Close(otherName)
			end
		end
	end
	opened[name] = true
	current.Screen:Open()
end

function UIController.Close(_self: any, name: string)
	local current = bound[name]
	if not current or not opened[name] then
		return
	end
	opened[name] = nil
	current.Screen:Close()
end

function UIController.IsOpen(_self: any, name: string): boolean
	return opened[name] == true
end

function UIController.Start(_self: any)
	trove:Add(task.spawn(function()
		watch(Players.LocalPlayer:WaitForChild("PlayerGui"))
	end))
	trove:Add(task.delay(missingWarningDelay, function()
		for name in modules do
			if not bound[name] then
				warn(
					`[UIController] Still waiting for the {name} screen: add a ScreenGui named {name} to StarterGui (it appears in PlayerGui when the character spawns)`
				)
			end
		end
	end))
end

function UIController.Destroy(_self: any)
	trove:Clean()
	for name in bound do
		unbind(name)
	end
	table.clear(opened)
end

return UIController
