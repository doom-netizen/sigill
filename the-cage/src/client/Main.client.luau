--!strict
-- THE CAGE client bootstrap: wires remotes -> animator / FX / camera / input / UI.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local ClientState = require(script.Parent.ClientState)
local RigAnimator = require(script.Parent.RigAnimator)
local FX = require(script.Parent.FX)
local CameraController = require(script.Parent.CameraController)
local InputController = require(script.Parent.InputController)
local Menu = require(script.Parent.Menu)
local HUD = require(script.Parent.HUD)

local player = Players.LocalPlayer

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)

RigAnimator.init()
FX.init()
CameraController.init()
InputController.init()
HUD.build()
Menu.build()

---------------------------------------------------------------------------
-- mode switching (menu / lobby / fight)
---------------------------------------------------------------------------
local menuShown: boolean? = nil
local function applyMode()
	local fighting = ClientState.isFighting()
	if fighting then
		ClientState.inMenu = false
	end
	if menuShown ~= ClientState.inMenu then
		menuShown = ClientState.inMenu
		Menu.setVisible(ClientState.inMenu)
	end
	CameraController.setMode(if fighting then "fight" elseif ClientState.inMenu then "menu" else "lobby")
	UserInputService.MouseIconEnabled = not fighting or ClientState.match.state == "matchEnd"
end

local function openMenu()
	if ClientState.isFighting() then
		return
	end
	ClientState.inMenu = true
	applyMode()
end

Menu.onWalkAround = function()
	ClientState.inMenu = false
	applyMode()
end

HUD.onBackToMenu = function()
	openMenu()
end

Menu.onSettings = function(s)
	FX.settings.blood = s.blood ~= false
	CameraController.shakeScale = s.shake or 1
	Remotes.event("Lobby"):FireServer("settings", s)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.ButtonSelect then
		if ClientState.inMenu then
			Menu.onWalkAround()
		else
			openMenu()
		end
	end
end)

---------------------------------------------------------------------------
-- remotes
---------------------------------------------------------------------------
Remotes.event("Anim").OnClientEvent:Connect(function(model: Model, name: string, speed: number, opts)
	if typeof(model) == "Instance" and model:IsA("Model") and typeof(name) == "string" then
		RigAnimator.play(model, name, speed, opts)
	end
end)

FX.onAnyHit = function(kind, data)
	local target = data.model :: Model?
	local attacker = data.attacker :: Model?
	local dmg = (data.dmg or 8) :: number
	if kind == "hit" and target then
		RigAnimator.flinch(target, data.dir or Vector3.zero, math.clamp(dmg / 10, 0.3, 2))
		local stop = 0.035 + math.min(dmg, 20) * 0.004
		RigAnimator.hitStop(target, stop)
		if attacker then
			RigAnimator.hitStop(attacker, stop)
		end
	end
	local me = player.Character
	if me and (target == me or attacker == me) then
		CameraController.shake(if kind == "parry" then 0.45 else math.clamp(dmg / 26, 0.12, 0.8))
		if data.heavy or kind == "parry" then
			CameraController.punchFOV(if kind == "parry" then -6 else 5)
		end
	end
	if kind == "parry" then
		local defender = data.model :: Model?
		if defender == me then
			HUD.announce("PARRY!", Color3.fromRGB(140, 200, 255), 0.7)
		elseif data.attacker == me then
			HUD.announce("PARRIED!", Color3.fromRGB(255, 90, 80), 0.7)
		end
	end
end

Remotes.event("FX").OnClientEvent:Connect(function(kind: string, data)
	if typeof(kind) == "string" and typeof(data) == "table" then
		FX.handle(kind, data)
		local me = player.Character
		if kind == "dodged" and data.model == me then
			HUD.announce("DODGED", Color3.fromRGB(200, 200, 200), 0.5)
		elseif kind == "guardbreak" and data.model == me then
			HUD.announce("GUARD BROKEN", Color3.fromRGB(255, 120, 60), 0.8)
		elseif kind == "armorbreak" then
			HUD.toast(string.upper((data.model :: Model).Name) .. "'S " .. string.upper(tostring(data.piece)) .. " BROKE", Color3.fromRGB(120, 170, 220))
		end
	end
end)

Remotes.event("Match").OnClientEvent:Connect(function(snapshot)
	if typeof(snapshot) ~= "table" then
		return
	end
	local wasFighting = ClientState.isFighting()
	ClientState.match = snapshot
	local fighting = ClientState.isFighting()
	if fighting then
		ClientState.queued = nil
		Menu.refreshQueue()
	end
	if wasFighting and not fighting then
		-- match over and cleaned up: go straight back to the main menu (not free roam)
		InputController.resetLocal()
		HUD.hideResults()
		ClientState.inMenu = true
	end
	applyMode() -- cheap: only acts on changes (also re-shows the mouse for the results screen)
	ClientState.emit("match", snapshot)
end)

local function applyProfile(p)
	if typeof(p) ~= "table" then
		return
	end
	ClientState.profile = p
	if p.settings then
		FX.settings.blood = p.settings.blood ~= false
		CameraController.shakeScale = p.settings.shake or 1
	end
	Menu.refreshProfile()
end
Remotes.event("Profile").OnClientEvent:Connect(applyProfile)

Remotes.event("Notify").OnClientEvent:Connect(function(text: string, color: Color3?)
	if typeof(text) == "string" then
		HUD.toast(text, color)
	end
end)

Remotes.event("LobbyState").OnClientEvent:Connect(function(state)
	Menu.setLobby(if typeof(state) == "table" then state else nil)
end)

---------------------------------------------------------------------------
-- startup
---------------------------------------------------------------------------
task.spawn(function()
	local ok, prof = pcall(function()
		return Remotes.func("GetProfile"):InvokeServer()
	end)
	if ok then
		applyProfile(prof)
	end
end)
Remotes.event("Lobby"):FireServer("sync")
applyMode()

player.CharacterAdded:Connect(function()
	task.wait()
	applyMode()
end)

-- optional ambience (set ids in Config.SOUNDS)
for _, key in { "AmbientHum", "CrowdLoop" } do
	local id = (Config.SOUNDS :: any)[key]
	if id and id ~= "" then
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Looped = true
		s.Volume = 0.25
		s.Parent = SoundService
		s:Play()
	end
end
