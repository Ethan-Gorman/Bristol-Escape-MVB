--!strict
-- nickname + role: shown on the boss bar and the arena screen.
-- Boss2-5 are configured ahead of their arenas (next round); only Boss1 has an arena so far.
local Bosses = {
	Boss1 = {
		nickname = "J-bomb",
		role = "Webmaster",
		template = "Boss1", -- ServerStorage.Bosses.<template>
		maxHealth = 1200,
		walkSpeed = 12,
		contactDamage = 12, contactRange = 7, contactCooldown = 1,
		slamDamage = 30, slamRadius = 16, slamWindup = 1.2, slamEvery = 6,
		phase2At = 0.5,
		phase2WalkSpeed = 18, phase2SlamEvery = 4,
		volleyEvery = 5, volleyCount = 6, volleyDamage = 12, volleySpeed = 45,
	},
	Boss2 = {
		nickname = "Triple T",
		role = "Secretary",
		template = "Boss1",
		maxHealth = 2000,
		walkSpeed = 13,
		contactDamage = 15, contactRange = 7, contactCooldown = 1,
		slamDamage = 35, slamRadius = 17, slamWindup = 1.1, slamEvery = 5.5,
		phase2At = 0.5,
		phase2WalkSpeed = 19, phase2SlamEvery = 3.8,
		volleyEvery = 4.5, volleyCount = 7, volleyDamage = 14, volleySpeed = 48,
	},
	Boss3 = {
		nickname = "Ethan",
		role = "Social Sec",
		template = "Boss1",
		maxHealth = 3000,
		walkSpeed = 14,
		contactDamage = 18, contactRange = 7, contactCooldown = 0.9,
		slamDamage = 40, slamRadius = 18, slamWindup = 1.0, slamEvery = 5,
		phase2At = 0.5,
		phase2WalkSpeed = 20, phase2SlamEvery = 3.5,
		volleyEvery = 4, volleyCount = 8, volleyDamage = 16, volleySpeed = 50,
	},
	Boss4 = {
		nickname = "Ballerina daisychina",
		role = "Vice President",
		template = "Boss1",
		maxHealth = 4200,
		walkSpeed = 15,
		contactDamage = 20, contactRange = 7, contactCooldown = 0.8,
		slamDamage = 45, slamRadius = 19, slamWindup = 0.9, slamEvery = 4.5,
		phase2At = 0.5,
		phase2WalkSpeed = 21, phase2SlamEvery = 3.2,
		volleyEvery = 3.5, volleyCount = 9, volleyDamage = 18, volleySpeed = 52,
	},
	President = {
		nickname = "big teeks",
		role = "President",
		template = "Boss1",
		maxHealth = 6000,
		walkSpeed = 16,
		contactDamage = 24, contactRange = 8, contactCooldown = 0.8,
		slamDamage = 50, slamRadius = 20, slamWindup = 0.85, slamEvery = 4,
		phase2At = 0.5,
		phase2WalkSpeed = 22, phase2SlamEvery = 3,
		volleyEvery = 3, volleyCount = 10, volleyDamage = 20, volleySpeed = 55,
	},
}

return Bosses
