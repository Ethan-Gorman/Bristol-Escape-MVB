--!strict
-- values[tier + 1] is the stat at that tier (tier 0 = base). costs[n] buys tier n.
local Upgrades = {
	Order = { "Health", "Speed", "Damage" },
	Stats = {
		Health = { display = "Max Health", values = { 100, 130, 170, 220 }, costs = { 60, 180, 450 } },
		Speed = { display = "Walk Speed", values = { 16, 19, 22, 25 }, costs = { 50, 150, 400 } },
		Damage = { display = "Damage", values = { 1, 1.3, 1.7, 2.2 }, costs = { 75, 200, 500 }, suffix = "x" },
	},
}

return Upgrades
