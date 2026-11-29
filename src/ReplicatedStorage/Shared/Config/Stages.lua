--!strict
-- Ordered list of stages. A stage unlocks when the previous one is cleared
-- AND the player has learned at least requiresSkills skill-tree skills.
-- To add a level: build Workspace.Stages.<area> with a "Start" part, add an entry here
-- (the single lift in Workspace.MVB.Interior.Hall.Lifts shows every stage in a level menu).

export type Stage = {
	id: string,
	kind: "Obby" | "Boss",
	title: string,
	name: string,
	area: string,
	reward: number, -- gold for first clear
	repeatReward: number, -- gold for later clears
	requiresSkills: number,
	boss: string?,
	credits: number?, -- skill-tree credits for the first clear (default: 1 for levels, 2 for bosses)
}

local Stages: { Stage } = {
	{
		id = "L1",
		kind = "Obby",
		title = "Level 1",
		name = "The Atrium",
		area = "Level1",
		reward = 100,
		repeatReward = 25,
		requiresSkills = 0,
	},
	{
		id = "L2",
		kind = "Obby",
		title = "Level 2",
		name = "Booth Street",
		area = "Level2",
		reward = 150,
		repeatReward = 35,
		requiresSkills = 1,
	},
	{
		id = "B1",
		kind = "Boss",
		title = "Boss 1",
		name = "J-bomb, the Webmaster",
		area = "Boss1",
		reward = 400,
		repeatReward = 100,
		requiresSkills = 3,
		boss = "Boss1",
	},
}

return Stages
