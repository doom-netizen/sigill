--!strict
-- Small shared store for the client: latest match snapshot, profile, UI mode.

local Players = game:GetService("Players")

local ClientState = {}

ClientState.match = { state = "idle", queue = {} } :: { [string]: any }
ClientState.profile = nil :: { [string]: any }?
ClientState.inMenu = true
ClientState.queued = nil :: { [string]: any }?

local listeners: { [string]: { (...any) -> () } } = {}

function ClientState.on(event: string, fn: (...any) -> ())
	listeners[event] = listeners[event] or {}
	table.insert(listeners[event], fn)
end

function ClientState.emit(event: string, ...: any)
	for _, fn in listeners[event] or {} do
		task.spawn(fn, ...)
	end
end

-- my slot index in the current match (1/2) or nil
function ClientState.mySlot(): number?
	local m = ClientState.match
	if not m.slots then
		return nil
	end
	local me = Players.LocalPlayer
	for i, s in m.slots do
		if s.userId == me.UserId and s.model == me.Character then
			return i
		end
	end
	return nil
end

function ClientState.opponentModel(): Model?
	local i = ClientState.mySlot()
	if not i then
		return nil
	end
	local other = ClientState.match.slots[if i == 1 then 2 else 1]
	return other and other.model
end

function ClientState.isFighting(): boolean
	return ClientState.mySlot() ~= nil and ClientState.match.state ~= "idle"
end

return ClientState
