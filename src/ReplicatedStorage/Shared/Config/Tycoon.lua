-- AI startup tycoon: 7 levels, 49 purchases, then IPO and "raise the next round" (rebirth).
--
-- Pacing: costs grow ~1.31x per purchase, income ~1.15x, so every purchase takes longer than the last.
-- Simulated first round (buying the cheapest available as soon as affordable, no hype/VC bonuses):
--   Garage 8 min, Seed Office 22 min, RAG Lab 49 min, MCP Farm 1h37, Training 3h12, Penthouse 6h07, IPO ~12h.
-- Later rounds are faster thanks to the +50% per round bonus.
--
-- kinds:
--   Dropper     GPU-ish machine that drops token cubes onto the level's conveyor (rate = gold/s before multipliers)
--   Income      passive gold/s into the pending pile
--   Multiplier  multiplies all income (mult)
--   WeaponGiver grants a tycoon-exclusive weapon (item) permanently
--   TechBro     a tech-bro NPC you can talk to (npc = Config.NPCs id), small passive income
--   Floor       unlocks the next level (reveals = the level it reveals)
--   IPO         finishes the round: payout + credits, then "Raise" appears
--   Raise       rebirth into the next funding round (+50% income, permanent)
-- slot: where on its level the item + its buy pad go (see SLOTS below)

local Tycoon = {}

Tycoon.LevelHeight = 14
Tycoon.DropInterval = 3
Tycoon.ConveyorSpeed = 12
Tycoon.RoundBonus = 0.5 -- each funding round: +50% income
Tycoon.HypeWindow = 20 -- buy again within this many seconds to grow the Hype Streak
Tycoon.HypeMax = 10 -- streak cap; each step is +10% income
Tycoon.IPOPayout = 10000 -- x (round + 1) gold
Tycoon.IPOCredits = 3
Tycoon.VCEvery = { 240, 360 } -- seconds between "VC wants in!" bonus pads per owned plot
Tycoon.VCSeconds = 45 -- the VC pad pays this many seconds of current income

Tycoon.Levels = {
	[0] = "Garage MVP",
	[1] = "Seed Office",
	[2] = "RAG Lab",
	[3] = "MCP Server Farm",
	[4] = "Training Run",
	[5] = "AGI Penthouse",
	[6] = "Rooftop",
}

-- local positions on each level (x, z), relative to the plot centre; item model + buy pad
Tycoon.Slots = {
	D1 = { item = Vector2.new(-18, 6), pad = Vector2.new(-18, -0.5) },
	D2 = { item = Vector2.new(-8, 6), pad = Vector2.new(-8, -0.5) },
	D3 = { item = Vector2.new(2, 6), pad = Vector2.new(2, -0.5) },
	A = { item = Vector2.new(-18, -12), pad = Vector2.new(-18, -5.5) },
	B = { item = Vector2.new(-6, -12), pad = Vector2.new(-6, -5.5) },
	C = { item = Vector2.new(6, -12), pad = Vector2.new(6, -5.5) },
	E = { item = Vector2.new(16, -11), pad = Vector2.new(16, -5.5) },
}

-- (id, level, slot, kind, name, model, extra)
local list = {
	-- Garage MVP
	{ "g1", 0, "D1", "Dropper", "Laptop Token Miner", "laptop" },
	{ "g2", 0, "A", "Income", "Hire a Prompt Engineer", "desk" },
	{ "g3", 0, "D2", "Dropper", "RGB Gaming Laptop", "laptop" },
	{ "g4", 0, "B", "Income", "Pitch at a Hackathon", "stage" },
	{ "g5", 0, "D3", "Dropper", "Ship a ChadGPT Wrapper", "server" },
	{ "g6", 0, "C", "TechBro", "Hire Chad (CEO)", "techbro", { npc = "TB1" } },
	{ "g7", 0, "E", "Floor", "Unlock the Seed Office", "none", { reveals = 1 } },
	-- Seed Office
	{ "s1", 1, "D1", "Dropper", "GPU Rack", "gpu" },
	{ "s2", 1, "A", "Income", "Vibe-Coding Desk", "desk" },
	{ "s3", 1, "B", "WeaponGiver", "Pitch Deck (weapon)", "giver", { item = "PitchDeck" } },
	{ "s4", 1, "D2", "Dropper", "Clawd API Key", "server" },
	{ "s5", 1, "D3", "Multiplier", "Free Kombucha Fridge", "fridge", { mult = 1.2 } },
	{ "s6", 1, "C", "TechBro", "Hire Brayden (Growth Hacker)", "techbro", { npc = "TB2" } },
	{ "s7", 1, "E", "Floor", "Unlock the RAG Lab", "none", { reveals = 2 } },
	-- RAG Lab
	{ "r1", 2, "D1", "Dropper", "Vector Database", "server" },
	{ "r2", 2, "D2", "Dropper", "RAG Pipeline", "gpu" },
	{ "r3", 2, "A", "Income", "Embedding Fridge", "fridge" },
	{ "r4", 2, "B", "WeaponGiver", "Series A Sabre (weapon)", "giver", { item = "SeriesASabre" } },
	{ "r5", 2, "D3", "Multiplier", "Hallucination Filter", "pillar", { mult = 1.25 } },
	{ "r6", 2, "C", "TechBro", "Hire Kyle (Head of Vibes)", "techbro", { npc = "TB3" } },
	{ "r7", 2, "E", "Floor", "Unlock the MCP Server Farm", "none", { reveals = 3 } },
	-- MCP Server Farm
	{ "m1", 3, "D1", "Dropper", "MCP Server", "server" },
	{ "m2", 3, "D2", "Dropper", "Tool-Calling Cluster", "gpu" },
	{ "m3", 3, "A", "Multiplier", "Liquid Cooling Loop", "pillar", { mult = 1.25 } },
	{ "m4", 3, "B", "Income", "Agentic Workflow", "desk" },
	{ "m5", 3, "D3", "Dropper", "Context Window Expander", "server" },
	{ "m6", 3, "C", "TechBro", "Hire Tanner (10x Engineer)", "techbro", { npc = "TB4" } },
	{ "m7", 3, "E", "Floor", "Unlock the Training Run", "none", { reveals = 4 } },
	-- Training Run
	{ "t1", 4, "D1", "Dropper", "H-1000 GPU Wall", "gpu" },
	{ "t2", 4, "D2", "Dropper", "Synthetic Data Firehose", "server" },
	{ "t3", 4, "A", "Income", "Fine-tune a Clawd-ish Model", "desk" },
	{ "t4", 4, "B", "WeaponGiver", "Hype Train Hammer (weapon)", "giver", { item = "HypeTrainHammer" } },
	{ "t5", 4, "D3", "Multiplier", "Benchmark Maxxer", "pillar", { mult = 1.3 } },
	{ "t6", 4, "C", "TechBro", "Hire Jaxon (Chief AGI Officer)", "techbro", { npc = "TB5" } },
	{ "t7", 4, "E", "Floor", "Unlock the AGI Penthouse", "none", { reveals = 5 } },
	-- AGI Penthouse
	{ "p1", 5, "A", "Income", "Neon Hype Gong", "gong" },
	{ "p2", 5, "B", "Multiplier", "Kombucha on Tap", "fridge", { mult = 1.3 } },
	{ "p3", 5, "D1", "Dropper", "Superintelligence Lamp", "gpu" },
	{ "p4", 5, "D2", "Dropper", "Gemmy x Llamarama Merger", "server" },
	{ "p5", 5, "D3", "Income", "Infinite-Context Hot Tub", "tub" },
	{ "p6", 5, "C", "TechBro", "Hire Rocco (Visionary)", "techbro", { npc = "TB6" } },
	{ "p7", 5, "E", "Floor", "Unlock the Rooftop", "none", { reveals = 6 } },
	-- Rooftop
	{ "f1", 6, "A", "Multiplier", "Rooftop LED Billboard", "billboard", { mult = 1.35 } },
	{ "f2", 6, "B", "Income", "Satellite Uplink to Investors", "dish" },
	{ "f3", 6, "D3", "Income", "Founder Helipad", "helipad" },
	{ "f4", 6, "D2", "WeaponGiver", "AGI Overclock Blade (weapon)", "giver", { item = "AGIOverclockBlade" } },
	{ "f5", 6, "D1", "Dropper", "Quantum MCP Mainframe", "gpu" },
	{ "f6", 6, "C", "TechBro", "Hire Blaze (Founder Mode)", "techbro", { npc = "TB7" } },
	{ "ipo", 6, "E", "IPO", "RING THE IPO BELL", "none" },
}

local function nice(n: number): number
	if n < 100 then
		return math.floor(n / 5 + 0.5) * 5
	end
	local mag = 10 ^ (math.floor(math.log10(n)) - 1)
	return math.floor(n / mag + 0.5) * mag
end

Tycoon.Buttons = {}
Tycoon.ById = {}
for i, row in list do
	local idx = i - 1
	local b = {
		id = row[1], level = row[2], slot = row[3], kind = row[4], name = row[5], model = row[6], order = i,
		cost = if idx == 0 then 0 else nice(25 * 1.31 ^ idx),
	}
	for k, v in row[7] or {} do
		b[k] = v
	end
	if b.kind == "Dropper" then
		b.rate = 0.25 * 1.15 ^ idx
	elseif b.kind == "Income" then
		b.rate = 0.2 * 1.15 ^ idx
	elseif b.kind == "TechBro" then
		b.rate = 0.1 * 1.15 ^ idx
	end
	if b.kind == "IPO" then
		b.cost = nice(b.cost * 1.5)
	end
	table.insert(Tycoon.Buttons, b)
	Tycoon.ById[b.id] = b
end
-- Personal buffs: owning these purchases buffs YOU (same keys as skill-tree effects, they stack with skills
-- and help in boss fights). Everything else pays gold, unlocks floors, or gives a weapon.
local BUFFS = {
	g4 = { speed = 1 }, -- hackathon cardio
	g6 = { dmg = 0.05 }, -- Chad: "crush it"
	g7 = { hp = 0.05 },
	s2 = { cdr = 0.03 },
	s5 = { regen = 0.004 }, -- kombucha
	s6 = { speed = 1, stamina = 0.1 }, -- Brayden
	s7 = { hp = 0.05 },
	r3 = { stamina = 0.1 },
	r5 = { crit = 0.03 },
	r6 = { hp = 0.1 }, -- Kyle
	r7 = { hp = 0.05 },
	m3 = { drAll = 0.03 },
	m4 = { cdr = 0.04 },
	m6 = { cdr = 0.05, range = 1 }, -- Tanner
	m7 = { hp = 0.05 },
	t3 = { dmg = 0.05 },
	t5 = { crit = 0.04 },
	t6 = { crit = 0.05, critMult = 0.2 }, -- Jaxon
	t7 = { hp = 0.05 },
	p1 = { dmg = 0.05 },
	p2 = { stamina = 0.2 },
	p5 = { regen = 0.008 }, -- hot tub
	p6 = { lifesteal = 0.01, dodge = 0.03 }, -- Rocco
	p7 = { hp = 0.05 },
	f2 = { drAll = 0.04 },
	f3 = { speed = 2 }, -- helipad
	f6 = { dmg = 0.1, drAll = 0.05 }, -- Blaze
}
for id, buff in BUFFS do
	Tycoon.ById[id].buff = buff
end

local BUFF_TEXT = {
	dmg = "+%d%% damage", speed = "+%d speed", hp = "+%d%% max HP", cdr = "+%d%% swing speed", crit = "+%d%% crit",
	critMult = "+%d%% crit damage", stamina = "+%d%% stamina", regen = "+%.1f%% HP/s", drAll = "+%d%% damage resist",
	lifesteal = "+%d%% lifesteal", dodge = "+%d%% dodge", range = "+%d reach",
}

local function rateText(r: number): string
	if r >= 1000 then
		return string.format("$%.1fK/s", r / 1000)
	elseif r >= 10 then
		return string.format("$%d/s", math.floor(r + 0.5))
	end
	return string.format("$%.2f/s", r)
end

-- One line describing what a purchase does (shown on its buy pad and in the purchase popup).
function Tycoon.EffectText(b): string
	local parts = {}
	if b.kind == "Dropper" or b.kind == "Income" or b.kind == "TechBro" then
		table.insert(parts, "+" .. rateText(b.rate))
	elseif b.kind == "Multiplier" then
		table.insert(parts, string.format("x%.2f all income", b.mult))
	elseif b.kind == "WeaponGiver" then
		table.insert(parts, "New weapon")
	elseif b.kind == "Floor" then
		table.insert(parts, "Opens " .. Tycoon.Levels[b.reveals])
	elseif b.kind == "IPO" then
		table.insert(parts, "Big payout + 3 skill credits")
	elseif b.kind == "Raise" then
		table.insert(parts, "Restart with +50% income forever")
	end
	for k, v in b.buff or {} do
		local fmt = BUFF_TEXT[k]
		if fmt then
			local shown = if k == "speed" or k == "range" then v elseif k == "regen" then v * 100 else math.floor(v * 100 + 0.5)
			table.insert(parts, string.format(fmt, shown))
		end
	end
	return table.concat(parts, "  ")
end

-- rebirth button (appears on the roof after the IPO)
Tycoon.Raise = { id = "raise", level = 6, slot = "E", kind = "Raise", name = "Raise the Next Round", model = "none", cost = 0, order = 999 }
Tycoon.ById.raise = Tycoon.Raise

-- What a button needs before it shows up:
--   level 0 items: nothing; items on level L: the Floor button that revealed L;
--   a Floor / IPO button: every other purchase on its level.
function Tycoon.Requirements(b): { string }
	local req = {}
	if b.kind == "Raise" then
		return { "ipo" }
	end
	if b.kind == "Floor" or b.kind == "IPO" then
		for _, o in Tycoon.Buttons do
			if o.level == b.level and o.id ~= b.id then
				table.insert(req, o.id)
			end
		end
	elseif b.level > 0 then
		for _, o in Tycoon.Buttons do
			if o.kind == "Floor" and o.reveals == b.level then
				table.insert(req, o.id)
			end
		end
	end
	return req
end

function Tycoon.RoundName(round: number): string
	local names = { "Seed", "Series A", "Series B", "Series C", "Series D", "Series E", "Pre-IPO", "Mega Round" }
	return names[math.min(round + 1, #names)] .. (if round >= #names then " " .. (round - #names + 2) else "")
end

return Tycoon
