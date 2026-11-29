-- Weapons + utility items. Ids are saved in player data, so never rename an existing id.
-- kind = "Weapon": damage per swing, range in studs, cooldown seconds; echo = repeat the hit for this fraction
-- kind = "Utility": effect + amount + duration, cooldown seconds
-- parts: extra shapes welded to the Handle; offset is relative to the Handle (the blade/tip end is -Z)
local Items = {}

Items.Rarities = {
	Common = { order = 1, color = Color3.fromRGB(200, 200, 200) },
	Rare = { order = 2, color = Color3.fromRGB(70, 150, 255) },
	Epic = { order = 3, color = Color3.fromRGB(190, 90, 255) },
	Legendary = { order = 4, color = Color3.fromRGB(255, 190, 40) },
	-- tycoon-exclusive (never in chests: no chest has a Startup weight)
	Startup = { order = 3, color = Color3.fromRGB(80, 255, 220) },
}

local N = Enum.Material.Neon
local function part(size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?)
	return { size = size, offset = offset, color = color, material = material, shape = shape }
end

Items.Items = {
	-- Common ------------------------------------------------------------------
	Ruler = {
		display = "Metre Ruler", kind = "Weapon", rarity = "Common", starter = true,
		damage = 10, range = 8, cooldown = 0.5,
		handleSize = Vector3.new(0.3, 0.15, 5), color = Color3.fromRGB(230, 200, 120),
	},
	Stapler = {
		display = "Heavy Stapler", kind = "Weapon", rarity = "Common",
		damage = 14, range = 7, cooldown = 0.55,
		handleSize = Vector3.new(0.8, 0.5, 2.4), color = Color3.fromRGB(60, 60, 70),
		parts = { part(Vector3.new(0.7, 0.35, 2.2), CFrame.new(0, 0.45, 0.05), Color3.fromRGB(200, 40, 40)) },
	},
	RubberDuck = {
		display = "Rubber Debug Duck", kind = "Weapon", rarity = "Common",
		damage = 13, range = 7.5, cooldown = 0.45,
		handleSize = Vector3.new(0.35, 0.35, 3), color = Color3.fromRGB(120, 85, 55),
		parts = {
			part(Vector3.new(1.7, 1.5, 1.9), CFrame.new(0, 0.2, -2.1), Color3.fromRGB(255, 215, 40), nil, Enum.PartType.Ball),
			part(Vector3.new(1.1, 1.1, 1.1), CFrame.new(0, 1.1, -2.5), Color3.fromRGB(255, 215, 40), nil, Enum.PartType.Ball),
			part(Vector3.new(0.5, 0.2, 0.5), CFrame.new(0, 1.0, -3.1), Color3.fromRGB(255, 120, 30)),
		},
	},
	-- Rare --------------------------------------------------------------------
	Keyboard = {
		display = "Mechanical Keyboard", kind = "Weapon", rarity = "Rare",
		damage = 20, range = 9, cooldown = 0.6,
		handleSize = Vector3.new(0.4, 1.6, 5), color = Color3.fromRGB(30, 30, 35),
		parts = { part(Vector3.new(0.08, 1.4, 4.8), CFrame.new(0.22, 0, 0), Color3.fromRGB(170, 80, 255), N) },
	},
	EthernetWhip = {
		display = "Ethernet Whip", kind = "Weapon", rarity = "Rare",
		damage = 18, range = 13, cooldown = 0.7,
		handleSize = Vector3.new(0.5, 0.5, 1.6), color = Color3.fromRGB(80, 80, 90),
		parts = {
			part(Vector3.new(0.25, 0.25, 2.6), CFrame.new(0, 0, -2.1) * CFrame.Angles(0.15, 0, 0), Color3.fromRGB(40, 110, 220)),
			part(Vector3.new(0.25, 0.25, 2.6), CFrame.new(0, 0.3, -4.5) * CFrame.Angles(0.05, 0, 0), Color3.fromRGB(40, 110, 220)),
			part(Vector3.new(0.25, 0.25, 2.6), CFrame.new(0, 0.35, -6.9) * CFrame.Angles(-0.1, 0, 0), Color3.fromRGB(40, 110, 220)),
			part(Vector3.new(0.6, 0.45, 0.8), CFrame.new(0, 0.2, -8.5), Color3.fromRGB(220, 235, 245), Enum.Material.Glass),
		},
	},
	EnergyDrink = {
		display = "Energy Drink", kind = "Utility", rarity = "Rare",
		effect = "Speed", amount = 10, duration = 8, cooldown = 20,
		handleSize = Vector3.new(0.7, 1.5, 0.7), color = Color3.fromRGB(80, 220, 120),
	},
	-- Epic --------------------------------------------------------------------
	LaptopHammer = {
		display = "Laptop Hammer", kind = "Weapon", rarity = "Epic",
		damage = 34, range = 10, cooldown = 0.75,
		handleSize = Vector3.new(2.6, 0.3, 4.5), color = Color3.fromRGB(170, 175, 185),
		parts = { part(Vector3.new(2.3, 0.05, 1.6), CFrame.new(0, 0.18, -1.2), Color3.fromRGB(60, 140, 255), N) },
	},
	SegfaultSaber = {
		display = "Segfault Saber", kind = "Weapon", rarity = "Epic",
		damage = 30, range = 10, cooldown = 0.5,
		handleSize = Vector3.new(0.4, 0.4, 1.6), color = Color3.fromRGB(40, 40, 46),
		parts = {
			part(Vector3.new(1.4, 0.3, 0.3), CFrame.new(0, 0, -0.85), Color3.fromRGB(150, 150, 160), Enum.Material.Metal),
			part(Vector3.new(0.25, 0.6, 5), CFrame.new(0, 0, -3.5), Color3.fromRGB(255, 40, 60), N),
		},
	},
	Coffee = {
		display = "Library Coffee", kind = "Utility", rarity = "Epic",
		effect = "Heal", amount = 60, duration = 0, cooldown = 25,
		handleSize = Vector3.new(0.8, 1.2, 0.8), color = Color3.fromRGB(110, 70, 40),
	},
	-- Legendary -----------------------------------------------------------------
	RecursionBlade = {
		display = "Recursion Blade", kind = "Weapon", rarity = "Legendary",
		damage = 38, range = 11, cooldown = 0.55, echo = 0.5,
		handleSize = Vector3.new(0.4, 0.4, 1.6), color = Color3.fromRGB(220, 170, 40),
		parts = {
			part(Vector3.new(1.6, 0.3, 0.3), CFrame.new(0, 0, -0.85), Color3.fromRGB(255, 200, 60), Enum.Material.Metal),
			part(Vector3.new(0.25, 0.8, 5.4), CFrame.new(0, 0, -3.7), Color3.fromRGB(80, 230, 255), N),
			part(Vector3.new(0.2, 0.3, 3.6), CFrame.new(0, 0.62, -2.9), Color3.fromRGB(255, 200, 60), N),
			part(Vector3.new(0.15, 0.2, 2.2), CFrame.new(0, 0.95, -2.3), Color3.fromRGB(80, 230, 255), N),
		},
	},
	QuantumKeyboard = {
		display = "Quantum Keyboard", kind = "Weapon", rarity = "Legendary",
		damage = 55, range = 13, cooldown = 0.75,
		handleSize = Vector3.new(0.4, 1.8, 5.6), color = Color3.fromRGB(20, 20, 26),
		parts = {
			part(Vector3.new(0.06, 0.15, 5.4), CFrame.new(0.23, 0.5, 0), Color3.fromRGB(80, 230, 255), N),
			part(Vector3.new(0.06, 0.15, 5.4), CFrame.new(0.23, -0.5, 0), Color3.fromRGB(255, 80, 220), N),
			part(Vector3.new(0.7, 0.7, 0.7), CFrame.new(0, 1.6, -1.4), Color3.fromRGB(80, 230, 255), N, Enum.PartType.Ball),
			part(Vector3.new(0.6, 0.6, 0.6), CFrame.new(0, 1.5, -3.0), Color3.fromRGB(255, 80, 220), N, Enum.PartType.Ball),
			part(Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 1.4, -4.4), Color3.fromRGB(255, 255, 255), N, Enum.PartType.Ball),
		},
	},
	-- Startup (AI tycoon weapon givers) -------------------------------------------
	PitchDeck = {
		display = "Pitch Deck", kind = "Weapon", rarity = "Startup",
		damage = 22, range = 9, cooldown = 0.55,
		handleSize = Vector3.new(0.3, 2.4, 4), color = Color3.fromRGB(245, 245, 245),
		parts = {
			part(Vector3.new(0.05, 1.8, 3.4), CFrame.new(0.18, 0.1, 0), Color3.fromRGB(80, 255, 220), N),
			part(Vector3.new(0.06, 0.5, 1.2), CFrame.new(0.2, 0.6, -0.8), Color3.fromRGB(255, 80, 180), N),
		},
	},
	SeriesASabre = {
		display = "Series A Sabre", kind = "Weapon", rarity = "Startup",
		damage = 32, range = 10, cooldown = 0.55,
		handleSize = Vector3.new(0.4, 0.4, 1.6), color = Color3.fromRGB(30, 30, 34),
		parts = {
			part(Vector3.new(1.4, 0.3, 0.3), CFrame.new(0, 0, -0.85), Color3.fromRGB(255, 215, 60), Enum.Material.Metal),
			part(Vector3.new(0.25, 0.7, 5.2), CFrame.new(0, 0, -3.6), Color3.fromRGB(60, 255, 120), N),
		},
	},
	HypeTrainHammer = {
		display = "Hype Train Hammer", kind = "Weapon", rarity = "Startup",
		damage = 45, range = 10, cooldown = 0.8,
		handleSize = Vector3.new(0.4, 0.4, 4.5), color = Color3.fromRGB(60, 60, 66),
		parts = {
			part(Vector3.new(2.6, 2.2, 2.2), CFrame.new(0, 0, -2.4), Color3.fromRGB(255, 60, 160), N),
			part(Vector3.new(2.7, 0.4, 2.3), CFrame.new(0, 0.6, -2.4), Color3.fromRGB(255, 255, 255), N),
		},
	},
	AGIOverclockBlade = {
		display = "AGI Overclock Blade", kind = "Weapon", rarity = "Startup",
		damage = 60, range = 12, cooldown = 0.6, echo = 0.3,
		handleSize = Vector3.new(0.45, 0.45, 1.8), color = Color3.fromRGB(20, 20, 24),
		parts = {
			part(Vector3.new(1.8, 0.35, 0.35), CFrame.new(0, 0, -0.95), Color3.fromRGB(80, 255, 220), N),
			part(Vector3.new(0.3, 0.9, 6), CFrame.new(0, 0, -4.1), Color3.fromRGB(255, 255, 255), N),
			part(Vector3.new(0.32, 0.25, 6), CFrame.new(0, 0.5, -4.1), Color3.fromRGB(255, 60, 200), N),
			part(Vector3.new(0.32, 0.25, 6), CFrame.new(0, -0.5, -4.1), Color3.fromRGB(80, 200, 255), N),
		},
	},
}

return Items
