-- EVEREST: NO JUMPING ALLOWED
-- Server entry point. Builds the whole mountain from studded parts at
-- startup, then runs weather, cold, cryptids and progress.

local StarterPlayer = game:GetService("StarterPlayer")
local Players = game:GetService("Players")

-- No jumping for anyone, ever.
StarterPlayer.CharacterUseJumpPower = true
StarterPlayer.CharacterJumpPower = 0
StarterPlayer.CharacterJumpHeight = 0
StarterPlayer.AutoJumpEnabled = false
-- Hold spawning until the mountain exists (otherwise you'd spawn inside it).
Players.CharacterAutoLoads = false

local modules = script.Parent
local LightingSetup = require(modules.LightingSetup)
local Weather = require(modules.Weather)
local Progress = require(modules.Progress)
local Tools = require(modules.Tools)
local Mountain = require(modules.Mountain)
local Features = require(modules.Features)
local EasterEggs = require(modules.EasterEggs)
local Cold = require(modules.Cold)
local Cryptids = require(modules.Cryptids)

LightingSetup.apply()
Weather.start()
Progress.init()
Tools.init()

local world = workspace:FindFirstChild("Everest") or Instance.new("Folder")
world.Name = "Everest"
world:ClearAllChildren()
world.Parent = workspace

-- remove the default baseplate if the place still has one
local baseplate = workspace:FindFirstChild("Baseplate")
if baseplate then
	baseplate:Destroy()
end
for _, child in workspace:GetChildren() do
	if child:IsA("SpawnLocation") then
		child:Destroy()
	end
end

local t0 = os.clock()
Mountain.build(world)
Features.build(world)
EasterEggs.build(world)
print(("[Everest] mountain built in %.2fs (%d parts)"):format(os.clock() - t0, #world:GetDescendants()))
workspace:SetAttribute("EverestReady", true)

Players.CharacterAutoLoads = true
for _, p in Players:GetPlayers() do
	if not p.Character then
		task.spawn(function()
			p:LoadCharacter()
		end)
	end
end

Cold.start()
Cryptids.start()
