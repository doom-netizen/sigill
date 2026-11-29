-- Net: the game's RemoteEvents. Client -> server events (SledDown,
-- BuyUpgrade) are validated on the server. Everything else is server -> client.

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
Net.Summit = remote("Summit") -- (mountainId, seconds, summits, secrets, best, reward)
Net.SledDown = remote("SledDown") -- client asks for the summit sled ride
Net.OpenShop = remote("OpenShop") -- server tells client to open the shop
Net.BuyUpgrade = remote("BuyUpgrade") -- (upgradeId) client -> server
Net.Knockback = remote("Knockback") -- (velocity, tumble) server -> client
Net.Gust = remote("Gust") -- (direction, speed, warnSeconds)
Net.IceWarning = remote("IceWarning") -- (landingPos, seconds)
Net.Photo = remote("Photo") -- (legendId, seed, caption, kind)
Net.Subtitle = remote("Subtitle") -- (text, seconds)
Net.Eerie = remote("Eerie") -- (kind, data) unseen events played locally
Net.Sleep = remote("Sleep") -- (seconds, dreamText)

folder.Parent = ReplicatedStorage

-- kind: "toast" | "danger" | "secret" | "clue" | "checkpoint" | "weather" | "dave" | "radio" | "coins"
function Net.notify(player: Player, kind: string, title: string, text: string?)
	Net.Notify:FireClient(player, kind, title, text or "")
end

function Net.notifyAll(kind: string, title: string, text: string?)
	Net.Notify:FireAllClients(kind, title, text or "")
end

return Net
