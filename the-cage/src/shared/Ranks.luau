--!strict
-- Rank ladder. Points ("REP") are earned by winning fights and lost by losing them.

export type Rank = { name: string, min: number, color: Color3 }

local Ranks = {}

Ranks.List = {
	{ name = "FRESH MEAT", min = 0, color = Color3.fromRGB(150, 150, 150) },
	{ name = "SCRAPPER", min = 60, color = Color3.fromRGB(176, 141, 103) },
	{ name = "BRAWLER", min = 160, color = Color3.fromRGB(205, 127, 50) },
	{ name = "BRUISER", min = 320, color = Color3.fromRGB(190, 190, 205) },
	{ name = "CONTENDER", min = 540, color = Color3.fromRGB(230, 190, 60) },
	{ name = "ENFORCER", min = 820, color = Color3.fromRGB(80, 200, 160) },
	{ name = "HEADLINER", min = 1200, color = Color3.fromRGB(90, 160, 255) },
	{ name = "WARLORD", min = 1700, color = Color3.fromRGB(170, 90, 255) },
	{ name = "KING OF B3", min = 2400, color = Color3.fromRGB(255, 70, 70) },
} :: { Rank }

function Ranks.forPoints(points: number): (Rank, number, Rank?)
	local idx = 1
	for i, r in Ranks.List do
		if points >= r.min then
			idx = i
		end
	end
	return Ranks.List[idx], idx, Ranks.List[idx + 1]
end

-- 0..1 progress towards the next rank
function Ranks.progress(points: number): number
	local cur, _, nxt = Ranks.forPoints(points)
	if not nxt then
		return 1
	end
	return math.clamp((points - cur.min) / (nxt.min - cur.min), 0, 1)
end

return Ranks
