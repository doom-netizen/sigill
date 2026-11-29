-- Layout: geometry of the stepped mountain.
--
-- Positions on a terrace are described by a perimeter parameter t in [0,1)
-- going around the square mountain. t = 0, .25, .5, .75 are the middles of the
-- +X, +Z, -X, -Z faces; corners are at .125, .375, .625, .875.
--
-- On every terrace you ARRIVE at A(k) and CLIMB UP at B(k) = A(k) + 0.75, so
-- the trail wraps three quarters of the way around. The last quarter, past
-- B(k), is a dead end around a corner: that is where the secrets hide.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Layout = {}

local NORMALS = { Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1) }
local TANGENTS = { Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1), Vector3.new(1, 0, 0) }

-- side index j (0..3), u in [-1,1) along that side, outward normal, path direction
function Layout.frame(t: number): (number, number, Vector3, Vector3)
	t = t % 1
	local j = math.floor((t + 0.125) / 0.25)
	if j >= 4 then
		j = 0
		t -= 1
	end
	local u = (t - j * 0.25) / 0.125
	return j, u, NORMALS[j + 1], TANGENTS[j + 1]
end

function Layout.side(j: number): (Vector3, Vector3)
	return NORMALS[j + 1], TANGENTS[j + 1]
end

function Layout.inner(k: number): number
	if k < 0 then
		return Config.R[0]
	end
	return Config.R[k + 1]
end

function Layout.outer(k: number): number
	if k < 0 then
		return Config.GROUND_HALF
	end
	return Config.R[k]
end

function Layout.mid(k: number): number
	if k < 0 then
		return Config.R[0] + 40
	end
	return (Layout.inner(k) + Layout.outer(k)) / 2
end

function Layout.width(k: number): number
	return Layout.outer(k) - Layout.inner(k)
end

function Layout.A(k: number): number
	return (0.75 * k) % 1
end

function Layout.B(k: number): number
	return (0.75 * (k + 1)) % 1
end

-- Ramp length (along the cliff) for a ramp ascent from terrace k.
function Layout.rampLength(k: number): number
	return math.min(64, Layout.inner(k) - 4)
end

-- World point on terrace k's walking surface at perimeter t, `radial` studs
-- from the center (measured along the face normal), raised by yOff.
function Layout.point(k: number, t: number, radial: number, yOff: number?): (Vector3, Vector3, Vector3)
	local _, u, n, tan = Layout.frame(t)
	local p = n * radial + tan * (u * radial)
	return Vector3.new(p.X, Config.H(k) + (yOff or 0), p.Z), n, tan
end

-- Same but with an explicit tangent offset s along side j (straight lines).
function Layout.strip(k: number, j: number, s: number, radial: number, yOff: number?): Vector3
	local n, tan = Layout.side(j)
	local p = n * radial + tan * s
	return Vector3.new(p.X, Config.H(k) + (yOff or 0), p.Z)
end

local function circDist(a: number, b: number): number
	return math.abs(((a - b + 0.5) % 1) - 0.5)
end
Layout.circDist = circDist

-- Is perimeter position t on terrace k free for random decoration?
function Layout.isClear(k: number, t: number): boolean
	local A, B = Layout.A(k), Layout.B(k)
	if circDist(t, A) < 0.04 then
		return false -- arrival + checkpoint
	end
	if circDist(t, B) < 0.03 then
		return false -- ascent
	end
	local ascent = Config.ASCENT[k]
	if ascent == "ramp" then
		local span = Layout.rampLength(k) / Layout.inner(k) * 0.125
		local d = (B - t) % 1
		if d < span + 0.02 then
			return false
		end
	end
	if circDist(t, A + 0.5) < 0.04 then
		return false -- crevasse
	end
	if circDist(t, A + 0.07) < 0.05 then
		return false -- camp / pickup
	end
	local past = (t - B) % 1
	if past > 0.03 and past < 0.235 then
		return false -- secret zone + barrier
	end
	return true
end

return Layout
