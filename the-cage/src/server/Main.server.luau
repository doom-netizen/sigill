--!strict
-- B3 server bootstrap. Order matters: remotes -> lighting/map -> services -> players.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
require(Shared.Remotes) -- creates all RemoteEvents/Functions

local LightingSetup = require(script.Parent.LightingSetup)
local MapBuilder = require(script.Parent.MapBuilder)
local DataService = require(script.Parent.DataService)
local CharacterService = require(script.Parent.CharacterService)
local CombatService = require(script.Parent.CombatService)
local MatchService = require(script.Parent.MatchService)
local BotAI = require(script.Parent.BotAI)
local AnimationLibrary = require(Shared.AnimationLibrary)

LightingSetup.apply()
MapBuilder.build()

DataService.init()
CombatService.init()
BotAI.init()
MatchService.init()
CharacterService.init(function(player)
	DataService.load(player)
end)

print(("[B3] Underground is open. %d animations loaded."):format(AnimationLibrary.count()))
