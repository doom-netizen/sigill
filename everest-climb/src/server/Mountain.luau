-- Mountain: the valley floor between the three mountains - ground, forests,
-- boulders, and the hidden spots for Lake Brr and the Lost Sock Dimension.
-- (The mountains themselves are built by Terrain.luau.)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Mountains = require(Shared:WaitForChild("Mountains"))
local Build = require(script.Parent.Build)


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

local function snowColor(rng: Random, base: Color3): Color3
	return base:Lerp(C.SnowShade, rng:NextNumber() * 0.6)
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
			if Vector3.new(rel.X, 0, rel.Z).Magnitude < m.radius + 12 + pad then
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

return Mountain
