-- Loot chests in Queen's Building. weights are relative chances per rarity; an item of that rarity is
-- then picked at random. Duplicates refund duplicateRefund * cost.
local Chests = {
	Freshers = {
		display = "Freshers' Chest", order = 1, color = Color3.fromRGB(190, 190, 195),
		cost = 80,
		weights = { Common = 60, Rare = 30, Epic = 10 },
		duplicateRefund = 0.4,
	},
	SecondYear = {
		display = "Second Year Chest", order = 2, color = Color3.fromRGB(70, 150, 255),
		cost = 250,
		weights = { Common = 20, Rare = 55, Epic = 22, Legendary = 3 },
		duplicateRefund = 0.4,
	},
	FinalYear = {
		display = "Final Year Chest", order = 3, color = Color3.fromRGB(190, 90, 255),
		cost = 600,
		weights = { Rare = 35, Epic = 50, Legendary = 15 },
		duplicateRefund = 0.4,
	},
	PhD = {
		display = "PhD Chest", order = 4, color = Color3.fromRGB(255, 190, 40),
		cost = 1500,
		weights = { Epic = 40, Legendary = 60 },
		duplicateRefund = 0.4,
	},
}

return Chests
