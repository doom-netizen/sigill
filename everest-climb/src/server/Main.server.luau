-- PEAKS: NO JUMPING ALLOWED
-- Server entry point. Builds three rough, climb-only mountains (Fuji, Everest,
-- K2) and the valley out of studded parts at startup, then runs weather,
-- vitals, hazards, legends, camping, progress and the checkpoint game pass.

local StarterPlayer = game:GetService("StarterPlayer")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- No jumping for anyone, ever.
StarterPlayer.CharacterUseJumpPower = true
StarterPlayer.CharacterJumpPower = 0
StarterPlayer.CharacterJumpHeight = 0
StarterPlayer.AutoJumpEnabled = false
-- Hold spawning until the world exists (otherwise you'd spawn inside a mountain).
Players.CharacterAutoLoads = false

local Mountains = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mountains"))

local modules = script.Parent
local LightingSetup = require(modules.LightingSetup)
local Weather = require(modules.Weather)
local Progress = require(modules.Progress)
local Tools = require(modules.Tools)
local Mountain = require(modules.Mountain)
local Terrain = require(modules.Terrain)
local PersonalCheckpoint = require(modules.PersonalCheckpoint)
local Features = require(modules.Features)
local Hub = require(modules.Hub)
local EasterEggs = require(modules.EasterEggs)
local Vitals = require(modules.Vitals)
local Camping = require(modules.Camping)
local Hazards = require(modules.Hazards)
local Legends = require(modules.Legends)

LightingSetup.apply()
Weather.start()

local world = workspace:FindFirstChild("Peaks") or Instance.new("Folder")
world.Name = "Peaks"
world:ClearAllChildren()
world.Parent = workspace

Progress.init()
Tools.init(world)
Tools.setHandler("Tent", Camping.place)
Tools.setHandler("Thermos", Vitals.drinkThermos)
PersonalCheckpoint.init(world)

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
Mountain.buildValley(world)
for _, m in Mountains.list do
	local folder = Terrain.build(world, m)
	Features.build(folder, m)
	task.wait() -- let the server breathe between mountains
end
Hub.build(world)
EasterEggs.build(world)
Camping.init(world)
print(("[Peaks] world built in %.2fs (%d instances)"):format(os.clock() - t0, #world:GetDescendants()))
workspace:SetAttribute("EverestReady", true)

Players.CharacterAutoLoads = true
for _, p in Players:GetPlayers() do
	if not p.Character then
		task.spawn(function()
			p:LoadCharacter()
		end)
	end
end

Vitals.start()
Hazards.start(world)
Legends.start()
