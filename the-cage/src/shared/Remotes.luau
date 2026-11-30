--!strict
-- Single place that defines every network remote. The server creates them, clients wait for them.
--
-- Client -> Server
--   Action(kind: string, payload: any)        attacks, block, dodge, mash, taunt
--   Lobby(kind: string, payload: any)         queue, leave queue, style, settings
--   GetProfile() -> profile                   (RemoteFunction)
--   GetLeaderboard() -> {{name, points}}      (RemoteFunction)
-- Server -> Client
--   Anim(model, animName, speed, opts)        play an animation on any fighter for everyone
--   FX(kind, data)                            blood / sparks / armour breaks / camera shake
--   Match(state)                              full match state snapshot for HUD
--   Knockback(velocity: Vector3)              owner-side velocity impulse (players own their physics)
--   Notify(text, color?)                      toast messages
--   Profile(profile)                          profile changed (rank up etc.)
--   LobbyState(lobby | nil)                   your private lobby (code, members, mode, rounds)

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EVENTS = { "Action", "Lobby", "Anim", "FX", "Match", "Knockback", "Notify", "Profile", "Cancel", "LobbyState" }
local FUNCTIONS = { "GetProfile", "GetLeaderboard" }

local Remotes = {}

local folder: Folder
if RunService:IsServer() then
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing then
		folder = existing :: Folder
	else
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for _, name in EVENTS do
		if not folder:FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = folder
		end
	end
	for _, name in FUNCTIONS do
		if not folder:FindFirstChild(name) then
			local r = Instance.new("RemoteFunction")
			r.Name = name
			r.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function Remotes.event(name: string): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

function Remotes.func(name: string): RemoteFunction
	return folder:WaitForChild(name) :: RemoteFunction
end

return Remotes
