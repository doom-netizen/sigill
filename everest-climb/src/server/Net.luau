-- Net: the game's RemoteEvents. Only SledDown goes client -> server, and the
-- server validates it. Everything else is server -> client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

local folder = Instance.new("Folder")
folder.Name = "EverestRemotes"

local function remote(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = folder
	return r
end

Net.Notify = remote("Notify") -- (kind, title, text)
Net.Traverse = remote("Traverse") -- (fromPos, toPos)
Net.Summit = remote("Summit") -- (seconds, summits, secrets, best)
Net.SledDown = remote("SledDown") -- client asks for the summit sled ride

folder.Parent = ReplicatedStorage

-- kind: "toast" | "danger" | "secret" | "clue" | "checkpoint" | "weather" | "dave"
function Net.notify(player: Player, kind: string, title: string, text: string?)
	Net.Notify:FireClient(player, kind, title, text or "")
end

function Net.notifyAll(kind: string, title: string, text: string?)
	Net.Notify:FireAllClients(kind, title, text or "")
end

return Net
