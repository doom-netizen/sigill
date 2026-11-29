-- Mountain: builds the studded world — the valley floor, and for each mountain
-- its cliff blocks, terrace snow slabs (with crevasse gaps and, on K2,
-- crumbling narrow ledges), rocky cliff faces and rough terrain on top.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Mountains = require(Shared:WaitForChild("Mountains"))
local Build = require(script.Parent.Build)
local Layout = require(script.Parent.Layout)

type Spec = Mountains.Spec

local C = Build.Colors
local Mountain = {}

-- Valley secrets near Everest base camp (the hub).
Mountain.LAKE_MIN = Vector3.new(325, 0, 260)
Mountain.LAKE_MAX = Vector3.new(395, 0, 340)
Mountain.SOCKS = Vector3.new(450, 0, -330)
Mountain.HUB_MIN = Vector3.new(250, 0, -220)
Mountain.HUB_MAX = Vector3.new(540, 0, 130)

local function box(parent: Instance, minV: Vector3, maxV: Vector3, color: Color3, opts: Build.PartOpts?): BasePart
	return Build.part(parent, maxV - minV, CFrame.new((minV + maxV) / 2), color, opts)
end

-- fill an XZ rectangle with parts no bigger than 1800 studs a side
local function fill(parent: Instance, x0: number, x1: number, z0: number, z1: number, y0: number, y1: number)
	local MAX = 1800
	local nx = math.ceil((x1 - x0) / MAX)
	local nz = math.ceil((z1 - z0) / MAX)
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			local a = x0 + (x1 - x0) * i / nx
			local b = x0 + (x1 - x0) * (i + 1) / nx
			local c = z0 + (z1 - z0) * j / nz
			local d = z0 + (z1 - z0) * (j + 1) / nz
			box(parent, Vector3.new(a, y0, c), Vector3.new(b, y1, d), C.Snow, { name = "Ground" })
		end
	end
end

local function buildGround(world: Instance)
	local g = Build.folder(world, "Ground")
	local W0, W1 = Config.WORLD_MIN, Config.WORLD_MAX
	local lo, hi = Mountain.LAKE_MIN, Mountain.LAKE_MAX
	local y0, y1 = -12, 0
	fill(g, W0.X, lo.X, W0.Z, W1.Z, y0, y1)
	fill(g, hi.X, W1.X, W0.Z, W1.Z, y0, y1)
	fill(g, lo.X, hi.X, W0.Z, lo.Z, y0, y1)
	fill(g, lo.X, hi.X, hi.Z, W1.Z, y0, y1)
	box(g, Vector3.new(lo.X, y0 - 2, lo.Z), Vector3.new(hi.X, y0, hi.Z), C.Abyss, { name = "LakeBed" })

	local wallOpts = { transparency = 1, name = "WorldEdge", smooth = true }
	box(g, Vector3.new(W0.X - 2, -12, W0.Z), Vector3.new(W0.X, 700, W1.Z), C.White, wallOpts)
	box(g, Vector3.new(W1.X, -12, W0.Z), Vector3.new(W1.X + 2, 700, W1.Z), C.White, wallOpts)
	box(g, Vector3.new(W0.X, -12, W0.Z - 2), Vector3.new(W1.X, 700, W0.Z), C.White, wallOpts)
	box(g, Vector3.new(W0.X, -12, W1.Z), Vector3.new(W1.X, 700, W1.Z + 2), C.White, wallOpts)
end

local function buildBlocks(world: Instance, m: Spec)
	local f = Build.folder(world, "Cliffs")
	for k = 0, m.SUMMIT do
		local R = m.R[k]
		local bottom = if k == 0 then -10 else m.H(k - 1) - Config.SLAB
		local top = if k == m.SUMMIT then m.H(k) else m.H(k) - Config.SLAB
		local c = m.center
		local p = box(f, Vector3.new(c.X - R, bottom, c.Z - R), Vector3.new(c.X + R, top, c.Z + R), m.rock(k), {
			name = "Block" .. k,
			studSides = true,
		})
		if k == m.SUMMIT then
			p.Color = C.Snow
		end
	end
end

-- Snow slabs: the walkable top of each terrace, cut where crevasses are
-- and (on K2) crumbled down to a narrow ledge in places.
local function buildSlabs(world: Instance, m: Spec)
	local f = Build.folder(world, "Terraces")
	for k = 0, m.LAST do
		local inner, outer = Layout.inner(m, k), Layout.outer(m, k)
		local yTop = m.H(k)
		local gapSide, gapLo, gapHi = -1, 0, 0
		if m.crevasse[k] then
			gapSide = Layout.frame(Layout.A(k) + 0.5)
			gapLo, gapHi = -Config.CREVASSE_WIDTH / 2, Config.CREVASSE_WIDTH / 2
		end
		local narrowSide, nLo, nHi = -1, 0, 0
		if Layout.hasNarrow(m, k) then
			local j, u = Layout.frame(Layout.A(k) + Layout.NARROW_T)
			local s = u * Layout.mid(m, k)
			local range = if j % 2 == 0 then outer else inner
			if math.abs(s) + Layout.NARROW_LEN / 2 < range - 4 then
				narrowSide, nLo, nHi = j, s - Layout.NARROW_LEN / 2, s + Layout.NARROW_LEN / 2
			end
		end
		for j = 0, 3 do
			local n, tan = Layout.side(j)
			local range = if j % 2 == 0 then outer else inner
			local cuts = {}
			if j == gapSide then
				table.insert(cuts, { gapLo, gapHi, 0 })
			end
			if j == narrowSide then
				table.insert(cuts, { nLo, nHi, Layout.NARROW_KEEP })
			end
			table.sort(cuts, function(a, b)
				return a[1] < b[1]
			end)
			-- walk along the strip: full pieces between cuts, partial pieces in them
			local pieces = {}
			local cursor = -range
			for _, cut in cuts do
				table.insert(pieces, { cursor, cut[1], outer })
				if cut[3] > 0 then
					table.insert(pieces, { cut[1], cut[2], inner + cut[3] })
				end
				cursor = cut[2]
			end
			table.insert(pieces, { cursor, range, outer })
			for _, pr in pieces do
				local a, b, out = pr[1], pr[2], pr[3]
				local len = b - a
				if len > 0.1 then
					local w = out - inner
					local center = n * ((inner + out) / 2) + tan * ((a + b) / 2)
					local size = if math.abs(n.X) > 0.5 then Vector3.new(w, Config.SLAB, len) else Vector3.new(len, Config.SLAB, w)
					local cf = CFrame.new(m.center.X + center.X, yTop - Config.SLAB / 2, m.center.Z + center.Z)
					local p = Build.part(f, size, cf, m.slab(k), { name = "Terrace" .. k, studSides = true })
					p:SetAttribute("Terrace", k)
				end
			end
		end
	end
end

-- Rocky chunks sticking out of every cliff face so walls look rough.
-- They always start well above the walkway so they never form stairs.
local function buildCliffFaces(world: Instance, m: Spec)
	local f = Build.folder(world, "CliffRocks")
	for k = 0, m.SUMMIT do
		local rng = Random.new(500 + k + #m.id * 1000)
		local R = m.R[k]
		local below = k - 1
		local yBase = m.H(below)
		local yTop = m.H(k)
		local col = m.rock(k)
		for j = 0, 3 do
			local n, tan = Layout.side(j)
			local count = math.floor(2 * R / (if m.narrows then 7 else 9))
			for _ = 1, count do
				local s = rng:NextNumber(-R + 3, R - 3)
				local t = j * 0.25 + (s / R) * 0.125
				if below >= 0 and not Layout.isClear(m, below, t) then
					continue
				end
				if below < 0 and Layout.circDist(t, Layout.B(-1)) < 0.05 then
					continue
				end
				local h = rng:NextNumber(3, 8)
				local y = rng:NextNumber(yBase + 6, math.max(yBase + 6, yTop - 2 - h / 2))
				local depth = rng:NextNumber(1.5, 4)
				local wid = rng:NextNumber(3, 8)
				local center = m.center + n * (R + depth / 2 - 0.5) + tan * s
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

local function snowColor(rng: Random, base: Color3): Color3
	return base:Lerp(C.SnowShade, rng:NextNumber() * 0.6)
end

-- Rough terrain on a terrace: low bumps (<= 1 stud: walk right over them),
-- gentle snow drifts, and boulders you walk around. K2 gets a lot more.
local function decorateTerrace(world: Instance, m: Spec, k: number)
	local f = Build.folder(world, "Decor" .. k)
	local rng = Random.new(1000 + k + #m.id * 77)
	local inner, outer = Layout.inner(m, k), Layout.outer(m, k)
	local w = outer - inner
	local perim = 8 * Layout.mid(m, k)
	local rough = if m.narrows then 1.6 else 1
	local base = m.slab(k)

	local function spot(margin: number): (Vector3?, number)
		for _ = 1, 6 do
			local t = rng:NextNumber()
			if Layout.isClear(m, k, t) then
				local r = rng:NextNumber(inner + margin, outer - margin)
				return (Layout.point(m, k, t, r)), t
			end
		end
		return nil, 0
	end

	for _ = 1, math.floor(perim / 18 * rough) do
		local p = spot(3)
		if p then
			local size = Vector3.new(rng:NextInteger(3, 8), rng:NextNumber(0.4, 1), rng:NextInteger(3, 8))
			Build.onGround(f, size, p, snowColor(rng, base), { name = "Bump" })
		end
	end

	for _ = 1, math.floor(perim / 40 * rough) do
		local p, t = spot(5)
		if p then
			local _, _, _, tan = Layout.frame(t)
			local dir = if rng:NextNumber() < 0.5 then tan else -tan
			local h = rng:NextNumber(0.8, 1.2)
			local len = rng:NextNumber(5, 9)
			local c = p + Vector3.new(0, h / 2, 0)
			Build.part(f, Vector3.new(rng:NextNumber(4, 8), h, len), CFrame.lookAt(c, c + dir), base, { class = "WedgePart", name = "Drift" })
		end
	end

	if w >= 18 then
		for _ = 1, math.floor(perim / 70 * rough) do
			local t = rng:NextNumber()
			if Layout.isClear(m, k, t) then
				local size = rng:NextNumber(4, math.min(9, w * 0.3))
				local r = outer - size / 2 - rng:NextNumber(0.5, 2)
				local p = Layout.point(m, k, t, r)
				local h = rng:NextNumber(4, 10)
				local col = m.rock(k):Lerp(C.RockDark, rng:NextNumber(0, 0.4))
				Build.onGround(f, Vector3.new(size, h, size), p, col, { name = "Boulder", studSides = true })
				Build.onGround(f, Vector3.new(size + 0.2, 0.6, size + 0.2), p + Vector3.new(0, h, 0), C.Snow, { name = "SnowCap" })
			end
		end
	end

	-- icy seracs on glacier terraces
	if (m.id == "Everest" and k == 0) or (m.id == "K2" and (k == 0 or k == 7 or k == 11)) then
		for _ = 1, math.floor(perim / 30) do
			local t = rng:NextNumber()
			if Layout.isClear(m, k, t) then
				local nearWall = rng:NextNumber() < 0.5
				local wid = rng:NextNumber(1.5, 4)
				local r = if nearWall then inner + wid / 2 + 0.5 else outer - wid / 2 - 0.5
				local p = Layout.point(m, k, t, r)
				local h = rng:NextNumber(5, 16)
				local col = C.Ice:Lerp(C.IceDeep, rng:NextNumber())
				Build.onGround(f, Vector3.new(wid, h, wid), p, col, { name = "Serac", transparency = 0.15, reflectance = 0.1 }, rng:NextNumber(0, 1))
			end
		end
	end

	-- trees on the low slopes (cherry blossoms on Fuji)
	if k <= 1 then
		for _ = 1, math.floor(perim / 90) do
			local t = rng:NextNumber()
			if Layout.isClear(m, k, t) then
				local tree = Build.pine(f, Layout.point(m, k, t, outer - 4), rng:NextNumber(0.7, 1.1), rng)
				if m.id == "Fuji" then
					for _, d in tree:GetDescendants() do
						if d:IsA("BasePart") and d.Color == C.Pine then
							d.Color = Color3.fromRGB(255, 170, 200)
						end
					end
				end
			end
		end
	end
end

local function decorateValley(world: Instance)
	local f = Build.folder(world, "ValleyDecor")
	local rng = Random.new(7)
	local W0, W1 = Config.WORLD_MIN, Config.WORLD_MAX
	local lo, hi = Mountain.LAKE_MIN, Mountain.LAKE_MAX
	local hubLo, hubHi = Mountain.HUB_MIN, Mountain.HUB_MAX

	local function blocked(p: Vector3, pad: number): boolean
		for _, m in Mountains.list do
			local rel = p - m.center
			local R = m.R[0] + 14 + pad
			if math.abs(rel.X) < R and math.abs(rel.Z) < R then
				return true
			end
			local bc = m.baseCamp
			if p.X > bc.X - 75 and p.X < bc.X + 75 and p.Z > bc.Z - 95 and p.Z < bc.Z + 95 then
				return true
			end
		end
		if p.X > hubLo.X - pad and p.X < hubHi.X + pad and p.Z > hubLo.Z - pad and p.Z < hubHi.Z + pad then
			return true
		end
		if p.X > lo.X - 6 - pad and p.X < hi.X + 6 + pad and p.Z > lo.Z - 6 - pad and p.Z < hi.Z + 6 + pad then
			return true
		end
		if (p - Mountain.SOCKS).Magnitude < 22 + pad then
			return true
		end
		return false
	end
	Mountain.blocked = blocked

	local function randomPoint(): Vector3
		return Vector3.new(rng:NextNumber(W0.X + 10, W1.X - 10), 0, rng:NextNumber(W0.Z + 10, W1.Z - 10))
	end

	for _ = 1, 700 do
		local p = randomPoint()
		if not blocked(p, 6) then
			local tree = Build.pine(f, p, rng:NextNumber(0.8, 1.6), rng)
			if (p - Mountains.Fuji.center).Magnitude < 500 then
				for _, d in tree:GetDescendants() do
					if d:IsA("BasePart") and d.Color == C.Pine then
						d.Color = Color3.fromRGB(255, 170, 200)
					end
				end
			end
		end
	end
	-- thick forest hiding Lake Brr and the Lost Sock Dimension
	for _, c in { (lo + hi) / 2, Mountain.SOCKS } do
		for _ = 1, 45 do
			local a = rng:NextNumber(0, math.pi * 2)
			local d = rng:NextNumber(45, 80)
			local p = c + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
			if not blocked(p, 4) then
				Build.pine(f, p, rng:NextNumber(1, 1.6), rng)
			end
		end
	end
	for _ = 1, 600 do
		local p = randomPoint()
		if not blocked(p, 0) then
			local size = Vector3.new(rng:NextInteger(3, 9), rng:NextNumber(0.4, 1), rng:NextInteger(3, 9))
			Build.onGround(f, size, p, snowColor(rng, C.Snow), { name = "Bump" })
		end
	end
	for _ = 1, 180 do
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

function Mountain.buildValley(world: Instance)
	buildGround(world)
	decorateValley(world)
end

function Mountain.build(world: Instance, m: Spec)
	local f = Build.folder(world, m.id)
	buildBlocks(f, m)
	buildSlabs(f, m)
	buildCliffFaces(f, m)
	for k = 0, m.LAST do
		decorateTerrace(f, m, k)
	end
	return f
end

return Mountain
