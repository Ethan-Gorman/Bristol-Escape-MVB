-- The Degree Planner: a skill tree spent with Credits.
-- Three branches (Degenerate / Locked In / Sporty Social) radiate from the centre; hybrids sit between
-- neighbouring branches and need a skill from each. Each branch ends in one ultimate (Q); you may only
-- own ONE ultimate ("your major"). Change Course refunds everything for gold.
--
-- effects keys (summed across owned skills):
--   dmg       +% damage (0.10 = +10%)            crit      crit chance (crits deal 2x + critMult)
--   critMult  extra crit multiplier               lifesteal heal this fraction of max HP per hit
--   dodge     chance to dodge a boss attack       hp        +% max health
--   speed     + walk speed                        cdr       weapon cooldown reduction (fraction)
--   range     + weapon reach (studs)              drSlam / drProj / drAll  damage reduction vs those hits
--   lowHpDmg  +% damage while under 35% HP        fifthHit  every 5th hit deals this multiplier
--   slideDmg  slide tackles hit bosses for this    slideHeal slide-tackle hit heals this fraction of max HP
--   stamina   +% max stamina and regen            regen     heal this fraction of max HP per second
--
-- pos = { angle (degrees, screen space: -90 = up), radius (0..0.5 of the tree canvas) }

local Skills = {}

Skills.Branches = {
	Degenerate = { display = "Degenerate", color = Color3.fromRGB(235, 90, 170), blurb = "Barely attends. Somehow thrives." },
	LockedIn = { display = "Locked In", color = Color3.fromRGB(80, 160, 255), blurb = "Lives in the library. Ships on time." },
	Sporty = { display = "Sporty Social", color = Color3.fromRGB(90, 210, 120), blurb = "Captain of everything. Knows everyone." },
	Hybrid = { display = "Hybrid", color = Color3.fromRGB(240, 200, 80), blurb = "Best of both worlds." },
}

Skills.UltimateDuration = 10
Skills.UltimateCooldown = 60
Skills.CreditBaseCost = 150 -- gold for the first bought credit
Skills.CreditCostStep = 100 -- each further bought credit costs this much more
Skills.RespecCost = 200 -- "Change Course"

Skills.Nodes = {
	-- Degenerate (down-left)
	{ id = "D1", branch = "Degenerate", name = "Meal Deal", short = "MD", cost = 1,
		desc = "+15% max health. Sandwich, crisps, drink: a balanced diet.", effects = { hp = 0.15 }, pos = { 150, 0.12 } },
	{ id = "D2", branch = "Degenerate", name = "Lucky Guess", short = "LG", cost = 1, requires = { "D1" },
		desc = "12% chance to crit for double damage. Didn't revise, still passed.", effects = { crit = 0.12 }, pos = { 138, 0.22 } },
	{ id = "D3", branch = "Degenerate", name = "3am Kebab", short = "KB", cost = 1, requires = { "D1" },
		desc = "Every hit heals 3% of your max health.", effects = { lifesteal = 0.03 }, pos = { 162, 0.22 } },
	{ id = "D4", branch = "Degenerate", name = "Wobbly Walk", short = "WW", cost = 2, requiresAny = { "D2", "D3" },
		desc = "15% chance to dodge boss attacks. Nobody can predict where you're going. Including you.", effects = { dodge = 0.15 }, pos = { 150, 0.31 } },
	{ id = "D5", branch = "Degenerate", name = "Last-Minute Panic", short = "LP", cost = 2, requires = { "D4" },
		desc = "Below 35% health you deal +50% damage.", effects = { lowHpDmg = 0.5 }, pos = { 150, 0.39 } },
	{ id = "DX", branch = "Degenerate", name = "Night Out", short = "ULT", cost = 3, requires = { "D5" }, ultimate = "NightOut",
		desc = "ULTIMATE (Q): for 10s every hit crits, +35% dodge and double lifesteal. Then you're Hungover: slowed for 4s.", effects = {}, pos = { 150, 0.47 } },

	-- Locked In (up)
	{ id = "L1", branch = "LockedIn", name = "Revision Timetable", short = "RT", cost = 1,
		desc = "+10% damage.", effects = { dmg = 0.10 }, pos = { -90, 0.12 } },
	{ id = "L2", branch = "LockedIn", name = "Touch Typing", short = "TT", cost = 1, requires = { "L1" },
		desc = "Weapons swing 15% faster.", effects = { cdr = 0.15 }, pos = { -102, 0.22 } },
	{ id = "L3", branch = "LockedIn", name = "Lecture Notes", short = "LN", cost = 1, requires = { "L1" },
		desc = "+2 studs weapon reach.", effects = { range = 2 }, pos = { -78, 0.22 } },
	{ id = "L4", branch = "LockedIn", name = "Debugger", short = "DB", cost = 2, requiresAny = { "L2", "L3" },
		desc = "You saw it coming: take 25% less damage from slams and projectiles.", effects = { drSlam = 0.25, drProj = 0.25 }, pos = { -90, 0.31 } },
	{ id = "L5", branch = "LockedIn", name = "Pomodoro", short = "PO", cost = 2, requires = { "L4" },
		desc = "Every 5th hit deals triple damage.", effects = { fifthHit = 3 }, pos = { -90, 0.39 } },
	{ id = "LX", branch = "LockedIn", name = "Deadline Mode", short = "ULT", cost = 3, requires = { "L5" }, ultimate = "Deadline",
		desc = "ULTIMATE (Q): for 10s +40% damage, 35% faster swings, and every hit adds a Bug to the boss (+3% damage taken per Bug, up to 10).", effects = {}, pos = { -90, 0.47 } },

	-- Sporty Social (down-right)
	{ id = "S1", branch = "Sporty", name = "Gym Membership", short = "GM", cost = 1,
		desc = "+2 walk speed.", effects = { speed = 2 }, pos = { 30, 0.12 } },
	{ id = "S2", branch = "Sporty", name = "Cardio", short = "CA", cost = 1, requires = { "S1" },
		desc = "+40% stamina and stamina regen.", effects = { stamina = 0.4 }, pos = { 18, 0.22 } },
	{ id = "S3", branch = "Sporty", name = "Five-a-Side", short = "5S", cost = 1, requires = { "S1" },
		desc = "Slide tackles (Sprint + C) into a boss deal 45 damage.", effects = { slideDmg = 45 }, pos = { 42, 0.22 } },
	{ id = "S4", branch = "Sporty", name = "Social Battery", short = "SB", cost = 2, requiresAny = { "S2", "S3" },
		desc = "Regenerate 1.5% of your max health every second.", effects = { regen = 0.015 }, pos = { 30, 0.31 } },
	{ id = "S5", branch = "Sporty", name = "Varsity Squad", short = "VS", cost = 2, requires = { "S4" },
		desc = "+20% max health and 10% less damage from everything.", effects = { hp = 0.2, drAll = 0.1 }, pos = { 30, 0.39 } },
	{ id = "SX", branch = "Sporty", name = "Captain's Rally", short = "ULT", cost = 3, requires = { "S5" }, ultimate = "Rally",
		desc = "ULTIMATE (Q): you and everyone within 40 studs heal 35%, get +6 speed and take 40% less damage for 10s. Your slide tackles deal triple.", effects = {}, pos = { 30, 0.47 } },

	-- Hybrids (between branches)
	{ id = "HDL", branch = "Hybrid", name = "Copied Homework", short = "CH", cost = 2, requires = { "D2", "L2" },
		desc = "Degenerate + Locked In: +8% crit chance and crits deal 2.6x.", effects = { crit = 0.08, critMult = 0.6 }, pos = { -150, 0.27 } },
	{ id = "HDL2", branch = "Hybrid", name = "Caffeine & Chaos", short = "C&C", cost = 2, requires = { "HDL" },
		desc = "+2% lifesteal and 10% faster swings.", effects = { lifesteal = 0.02, cdr = 0.1 }, pos = { -150, 0.37 } },
	{ id = "HLS", branch = "Hybrid", name = "Study Buddy", short = "SBd", cost = 2, requires = { "L3", "S2" },
		desc = "Locked In + Sporty: +10% damage and 10% less damage taken.", effects = { dmg = 0.1, drAll = 0.1 }, pos = { -30, 0.27 } },
	{ id = "HLS2", branch = "Hybrid", name = "Library Gym Combo", short = "LGC", cost = 2, requires = { "HLS" },
		desc = "+10% max health and +8% damage.", effects = { hp = 0.1, dmg = 0.08 }, pos = { -30, 0.37 } },
	{ id = "HSD", branch = "Hybrid", name = "Freshers' Week", short = "FW", cost = 2, requires = { "S3", "D3" },
		desc = "Sporty + Degenerate: slide tackles heal 8% max health, +2 speed.", effects = { slideHeal = 0.08, speed = 2 }, pos = { 90, 0.27 } },
	{ id = "HSD2", branch = "Hybrid", name = "Pitch Invader", short = "PI", cost = 2, requires = { "HSD" },
		desc = "+10% dodge and slide tackles deal +25 damage.", effects = { dodge = 0.1, slideDmg = 25 }, pos = { 90, 0.37 } },
}

Skills.ById = {}
for _, n in Skills.Nodes do
	Skills.ById[n.id] = n
end

Skills.Ultimates = {
	NightOut = { node = "DX", name = "Night Out", color = Color3.fromRGB(235, 90, 170) },
	Deadline = { node = "LX", name = "Deadline Mode", color = Color3.fromRGB(80, 160, 255) },
	Rally = { node = "SX", name = "Captain's Rally", color = Color3.fromRGB(90, 210, 120) },
}

function Skills.CreditCost(bought: number): number
	return Skills.CreditBaseCost + Skills.CreditCostStep * bought
end

-- Can `owned` (set of ids) learn node `id`? Returns ok, reason.
function Skills.CanLearn(owned: { [string]: boolean }, id: string, credits: number): (boolean, string?)
	local n = Skills.ById[id]
	if not n then
		return false, "Unknown skill"
	end
	if owned[id] then
		return false, "Already learned"
	end
	for _, r in n.requires or {} do
		if not owned[r] then
			return false, "Needs " .. Skills.ById[r].name
		end
	end
	if n.requiresAny then
		local any = false
		for _, r in n.requiresAny do
			any = any or owned[r] == true
		end
		if not any then
			local names = {}
			for _, r in n.requiresAny do
				table.insert(names, Skills.ById[r].name)
			end
			return false, "Needs " .. table.concat(names, " or ")
		end
	end
	if n.ultimate then
		for oid in owned do
			local o = Skills.ById[oid]
			if o and o.ultimate then
				return false, "You can only major in one subject - Change Course to switch"
			end
		end
	end
	if credits < n.cost then
		return false, string.format("Needs %d credits", n.cost)
	end
	return true, nil
end

return Skills
