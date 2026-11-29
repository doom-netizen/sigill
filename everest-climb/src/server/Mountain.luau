-- Mountain: builds the studded mountain itself — ground, cliff blocks,
-- terrace snow slabs (with crevasse gaps), rocky cliff faces and rough
-- (but never jump-required) terrain on top.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Build = require(script.Parent.Build)
local Layout = require(script.Parent.Layout)

local C = Build.Colors
local Mountain = {}

-- Secret spots on the ground that need a hole in the ground part.
Mountain.LAKE_MIN = Vector3.new(325, 0, 260)
Mountain.LAKE_MAX = Vector3.new(395, 0, 340)
Mountain.SOCKS = Vector3.new(450, 0, -330)
Mountain.BASE_CAMP = Vector3.new(320, 0, -60)

local function rockColor(k: number): Color3
	if k <= 1 then
		return C.Rock
	elseif k <= 4 then
		return C.RockLight
	elseif k <= 6 then
		return C.Yellow
	end
	return C.RockDark
end
Mountain.rockColor = rockColor

local function box(parent: Instance, minV: Vector3, maxV: Vector3, color: Color3, opts: Build.PartOpts?): BasePart
	local size = maxV - minV
	return Build.part(parent, size, CFrame.new((minV + maxV) / 2), color, opts)
end

local function buildGround(world: Instance)
	local g = Build.folder(world, "Ground")
	local G = Config.GROUND_HALF
	local lo, hi = Mountain.LAKE_MIN, Mountain.LAKE_MAX
	local y0, y1 = -12, 0
	local opts = { name = "Ground" }
	box(g, Vector3.new(-G, y0, -G), Vector3.new(lo.X, y1, G), C.Snow, opts)
	box(g, Vector3.new(hi.X, y0, -G), Vector3.new(G, y1, G), C.Snow, opts)
	box(g, Vector3.new(lo.X, y0, -G), Vector3.new(hi.X, y1, lo.Z), C.Snow, opts)
	box(g, Vector3.new(lo.X, y0, hi.Z), Vector3.new(hi.X, y1, G), C.Snow, opts)
	-- the bottom of Lake Brr's basin
	box(g, Vector3.new(lo.X, y0 - 2, lo.Z), Vector3.new(hi.X, y0, hi.Z), C.Abyss, { name = "LakeBed" })

	-- invisible walls at the edge of the world
	local wallOpts = { transparency = 1, name = "WorldEdge", smooth = true }
	box(g, Vector3.new(-G - 2, -12, -G), Vector3.new(-G, 400, G), C.White, wallOpts)
	box(g, Vector3.new(G, -12, -G), Vector3.new(G + 2, 400, G), C.White, wallOpts)
	box(g, Vector3.new(-G, -12, -G - 2), Vector3.new(G, 400, -G), C.White, wallOpts)
	box(g, Vector3.new(-G, -12, G), Vector3.new(G, 400, G + 2), C.White, wallOpts)
end

local function buildBlocks(world: Instance)
	local f = Build.folder(world, "Cliffs")
	for k = 0, Config.SUMMIT_BLOCK do
		local R = Config.R[k]
		local bottom = if k == 0 then -10 else Config.H(k - 1) - Config.SLAB
		local top = if k == Config.SUMMIT_BLOCK then Config.H(k) else Config.H(k) - Config.SLAB
		local p = box(f, Vector3.new(-R, bottom, -R), Vector3.new(R, top, R), rockColor(k), { name = "Block" .. k, studSides = true })
		if k == Config.SUMMIT_BLOCK then
			p.Color = C.Snow
		end
	end
end

-- Snow slabs: the walkable top of each terrace, cut where crevasses are.
local function buildSlabs(world: Instance)
	local f = Build.folder(world, "Terraces")
	for k = 0, Config.LAST_TERRACE do
		local inner, outer = Layout.inner(k), Layout.outer(k)
		local w = outer - inner
		local yTop = Config.H(k)
		local gapSide, gapLo, gapHi = -1, 0, 0
		if Config.CREVASSE[k] then
			gapSide = Layout.frame(Layout.A(k) + 0.5)
			gapLo, gapHi = -Config.CREVASSE_WIDTH / 2, Config.CREVASSE_WIDTH / 2
		end
		for j = 0, 3 do
			local n, tan = Layout.side(j)
			local range = if j % 2 == 0 then outer else inner
			local pieces = { { -range, range } }
			if j == gapSide then
				pieces = { { -range, gapLo }, { gapHi, range } }
			end
			for _, pr in pieces do
				local a, b = pr[1], pr[2]
				local len = b - a
				local center = n * ((inner + outer) / 2) + tan * ((a + b) / 2)
				local size = if math.abs(n.X) > 0.5 then Vector3.new(w, Config.SLAB, len) else Vector3.new(len, Config.SLAB, w)
				local p = Build.part(f, size, CFrame.new(center.X, yTop - Config.SLAB / 2, center.Z), C.Snow, { name = "Terrace" .. k, studSides = true })
				p:SetAttribute("Terrace", k)
			end
		end
	end
end

-- Rocky chunks sticking out of every cliff face so walls look rough.
-- They always start well above the walkway so they never form stairs.
local function buildCliffFaces(world: Instance)
	local f = Build.folder(world, "CliffRocks")
	for k = 0, Config.SUMMIT_BLOCK do
		local rng = Random.new(500 + k)
		local R = Config.R[k]
		local below = k - 1 -- terrace this cliff rises from
		local yBase = Config.H(below)
		local yTop = Config.H(k)
		local col = rockColor(k)
		for j = 0, 3 do
			local n, tan = Layout.side(j)
			local count = math.floor(2 * R / 9)
			for _ = 1, count do
				local s = rng:NextNumber(-R + 3, R - 3)
				local t = j * 0.25 + (s / R) * 0.125
				if below >= 0 and not Layout.isClear(below, t) then
					continue
				end
				if below < 0 and Layout.circDist(t, Layout.B(-1)) < 0.05 then
					continue
				end
				local h = rng:NextNumber(3, 8)
				local y = rng:NextNumber(yBase + 6, math.max(yBase + 6, yTop - 2 - h / 2))
				local depth = rng:NextNumber(1.5, 4)
				local wid = rng:NextNumber(3, 8)
				local center = n * (R + depth / 2 - 0.5) + tan * s
				local size = if math.abs(n.X) > 0.5 then Vector3.new(depth, h, wid) else Vector3.new(wid, h, depth)
				local shade = col:Lerp(C.RockDark, rng:NextNumber(0, 0.35))
				Build.part(f, size, CFrame.new(center.X, y, center.Z), shade, { name = "Rock", studSides = true })
				if rng:NextNumber() < 0.6 then
					local cap = Vector3.new(size.X + 0.2, 0.6, size.Z + 0.2)
					Build.part(f, cap, CFrame.new(center.X, y + h / 2 + 0.3, center.Z), C.Snow, { name = "SnowCap" })
				end
			end
		end
	end
end

local function snowColor(rng: Random): Color3
	return C.Snow:Lerp(C.SnowShade, rng:NextNumber())
end

-- Rough terrain on a terrace: low bumps (<= 1 stud: walk right over them),
-- gentle snow drifts, and boulders you walk around.
local function decorateTerrace(world: Instance, k: number)
	local f = Build.folder(world, "Decor" .. k)
	local rng = Random.new(1000 + k)
	local inner, outer = Layout.inner(k), Layout.outer(k)
	local w = outer - inner
	local perim = 8 * Layout.mid(k)

	local function spot(margin: number): (Vector3?, number)
		for _ = 1, 6 do
			local t = rng:NextNumber()
			if Layout.isClear(k, t) then
				local r = rng:NextNumber(inner + margin, outer - margin)
				return (Layout.point(k, t, r)), t
			end
		end
		return nil, 0
	end

	for _ = 1, math.floor(perim / 18) do
		local p = spot(3)
		if p then
			local size = Vector3.new(rng:NextInteger(3, 8), rng:NextNumber(0.4, 1), rng:NextInteger(3, 8))
			Build.onGround(f, size, p, snowColor(rng), { name = "Bump" })
		end
	end

	for _ = 1, math.floor(perim / 40) do
		local p, t = spot(5)
		if p then
			local _, _, _, tan = Layout.frame(t)
			local dir = if rng:NextNumber() < 0.5 then tan else -tan
			local h = rng:NextNumber(0.8, 1.2)
			local len = rng:NextNumber(5, 9)
			local cf = CFrame.lookAt(p + Vector3.new(0, h / 2, 0), p + Vector3.new(0, h / 2, 0) + dir)
			Build.part(f, Vector3.new(rng:NextNumber(4, 8), h, len), cf, C.Snow, { class = "WedgePart", name = "Drift" })
		end
	end

	if w >= 18 then
		for _ = 1, math.floor(perim / 70) do
			local t = rng:NextNumber()
			if Layout.isClear(k, t) then
				local size = rng:NextNumber(4, math.min(9, w * 0.3))
				local r = outer - size / 2 - rng:NextNumber(0.5, 2)
				local p = Layout.point(k, t, r)
				local h = rng:NextNumber(4, 10)
				local col = rockColor(k):Lerp(C.RockDark, rng:NextNumber(0, 0.4))
				Build.onGround(f, Vector3.new(size, h, size), p, col, { name = "Boulder", studSides = true })
				Build.onGround(f, Vector3.new(size + 0.2, 0.6, size + 0.2), p + Vector3.new(0, h, 0), C.Snow, { name = "SnowCap" })
			end
		end
	end

	if k == 0 then
		-- Khumbu Icefall: jagged ice towers (seracs) along the edges
		for _ = 1, math.floor(perim / 30) do
			local t = rng:NextNumber()
			if Layout.isClear(k, t) then
				local nearWall = rng:NextNumber() < 0.5
				local wid = rng:NextNumber(1.5, 4)
				local r = if nearWall then inner + wid / 2 + 0.5 else outer - wid / 2 - 0.5
				local p = Layout.point(k, t, r)
				local h = rng:NextNumber(5, 16)
				local col = C.Ice:Lerp(C.IceDeep, rng:NextNumber())
				Build.onGround(f, Vector3.new(wid, h, wid), p, col, { name = "Serac", transparency = 0.15, reflectance = 0.1 }, rng:NextNumber(0, 1))
			end
		end
	end

	if k <= 1 then
		for _ = 1, math.floor(perim / 90) do
			local t = rng:NextNumber()
			if Layout.isClear(k, t) then
				Build.pine(f, Layout.point(k, t, outer - 4), rng:NextNumber(0.7, 1.1), rng)
			end
		end
	end
end

local function decorateGround(world: Instance)
	local f = Build.folder(world, "GroundDecor")
	local rng = Random.new(7)
	local G = Config.GROUND_HALF - 10
	local R0 = Config.R[0] + 14
	local bc = Mountain.BASE_CAMP
	local lo, hi = Mountain.LAKE_MIN, Mountain.LAKE_MAX

	local function blocked(p: Vector3, pad: number): boolean
		if math.abs(p.X) < R0 + pad and math.abs(p.Z) < R0 + pad then
			return true
		end
		if p.X > bc.X - 70 and p.X < bc.X + 70 and p.Z > bc.Z - 90 and p.Z < bc.Z + 90 then
			return true -- base camp + the walk to the first ramp
		end
		if p.X > lo.X - 6 - pad and p.X < hi.X + 6 + pad and p.Z > lo.Z - 6 - pad and p.Z < hi.Z + 6 + pad then
			return true
		end
		if (p - Mountain.SOCKS).Magnitude < 22 + pad then
			return true
		end
		return false
	end

	local function randomPoint(): Vector3
		return Vector3.new(rng:NextNumber(-G, G), 0, rng:NextNumber(-G, G))
	end

	for _ = 1, 320 do
		local p = randomPoint()
		if not blocked(p, 6) then
			Build.pine(f, p, rng:NextNumber(0.8, 1.6), rng)
		end
	end
	-- extra-thick forest hiding Lake Brr and the Lost Sock Dimension
	for _, c in { (lo + hi) / 2, Mountain.SOCKS } do
		for _ = 1, 45 do
			local a = rng:NextNumber(0, math.pi * 2)
			local d = rng:NextNumber(45, 80)
			local p = c + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
			if not blocked(p, 4) and math.abs(p.X) < G and math.abs(p.Z) < G then
				Build.pine(f, p, rng:NextNumber(1, 1.6), rng)
			end
		end
	end
	for _ = 1, 260 do
		local p = randomPoint()
		if not blocked(p, 0) then
			local size = Vector3.new(rng:NextInteger(3, 9), rng:NextNumber(0.4, 1), rng:NextInteger(3, 9))
			Build.onGround(f, size, p, snowColor(rng), { name = "Bump" })
		end
	end
	for _ = 1, 80 do
		local p = randomPoint()
		if not blocked(p, 8) then
			local s = rng:NextNumber(4, 14)
			local h = rng:NextNumber(4, 12)
			local col = C.Rock:Lerp(C.RockDark, rng:NextNumber(0, 0.5))
			local yaw = rng:NextNumber(0, 1.5)
			local d = s * rng:NextNumber(0.7, 1.3)
			Build.onGround(f, Vector3.new(s, h, d), p, col, { name = "Boulder", studSides = true }, yaw)
			Build.onGround(f, Vector3.new(s + 0.2, 0.6, d + 0.2), p + Vector3.new(0, h, 0), C.Snow, { name = "SnowCap" }, yaw)
		end
	end
end

function Mountain.build(world: Instance)
	buildGround(world)
	buildBlocks(world)
	buildSlabs(world)
	buildCliffFaces(world)
	for k = 0, Config.LAST_TERRACE do
		decorateTerrace(world, k)
	end
	decorateGround(world)
end

return Mountain
