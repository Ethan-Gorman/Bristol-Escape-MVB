-- Students in Queen's Building who explain the skill tree and chests (fictional characters).
-- Talking cycles through `lines` in a speech bubble (client-side, NPCDialogue LocalScript).
local NPCs = {
	{
		id = "Priya", name = "Priya", course = "Computer Science, 2nd year",
		shirt = Color3.fromRGB(70, 120, 200), skin = Color3.fromRGB(176, 125, 90),
		lines = {
			"New here? Welcome to the Degree Planner seminar!",
			"Clear a level for the first time and you earn a Credit. Bosses give two.",
			"Spend Credits on skills - press K anywhere, or use the kiosk in here.",
			"Short on Credits? You can buy them with gold, but each one costs more.",
		},
	},
	{
		id = "Freya", name = "Freya", course = "Physics, 1st year",
		shirt = Color3.fromRGB(225, 90, 170), skin = Color3.fromRGB(240, 200, 170),
		lines = {
			"Honestly I've been to like two lectures. I'm Degenerate and proud.",
			"Meal Deal, 3am Kebab, Lucky Guess... crits and healing, minimal effort.",
			"Wobbly Walk makes bosses miss you. Nobody knows where you're going.",
			"Night Out makes EVERY hit crit. The hangover after is... a choice.",
		},
	},
	{
		id = "Kwame", name = "Kwame", course = "Maths & Computer Science, 4th year",
		shirt = Color3.fromRGB(60, 140, 230), skin = Color3.fromRGB(105, 70, 50),
		lines = {
			"Locked In. Library 9 to 9. No regrets.",
			"Revision Timetable and Touch Typing first - more damage, faster swings.",
			"Pomodoro: every fifth hit does triple damage. Count your swings.",
			"Deadline Mode stacks Bugs on a boss. Every hit makes the next one hurt more.",
		},
	},
	{
		id = "Tom", name = "Tom", course = "Aerospace Engineering, 3rd year",
		shirt = Color3.fromRGB(80, 190, 110), skin = Color3.fromRGB(235, 190, 160),
		lines = {
			"Sporty Social all the way. Gym, Cardio, then Five-a-Side.",
			"With Five-a-Side, sprint and press C to slide tackle straight through a boss!",
			"Social Battery keeps you healing. Varsity Squad makes you tanky.",
			"Captain's Rally heals and shields the whole team. Bring your mates.",
		},
	},
	{
		id = "Lucy", name = "Lucy", course = "Engineering Design, 2nd year",
		shirt = Color3.fromRGB(240, 190, 60), skin = Color3.fromRGB(225, 180, 145),
		lines = {
			"The gold skills between the branches are hybrids.",
			"They need a skill from BOTH neighbouring branches - mixing is how you get strong.",
			"But you can only major in one subject: one ultimate, on Q.",
			"Change your mind? Change Course refunds every Credit for 200 gold.",
		},
	},
	{
		id = "Josh", name = "Josh", course = "Economics, 3rd year",
		shirt = Color3.fromRGB(150, 90, 200), skin = Color3.fromRGB(200, 150, 115),
		lines = {
			"Welcome to the Loot Hall. Chests are a sound investment, trust me.",
			"Freshers' is cheap. Second Year and Final Year get you Epics.",
			"The PhD Chest is where the Legendaries live - Recursion Blade hits twice!",
			"Duplicates refund 40% of the price. Not financial advice.",
		},
	},
}

-- Tech bros hired in the AI startup tycoon (one per floor). Not placed in Queen's (no spot).
local TECH = Color3.fromRGB(235, 195, 160)
local techBros = {
	{ "TB1", "Chad", "CEO, Garage MVP", Color3.fromRGB(30, 30, 34), {
		"Bro. We're basically AGI already.", "It's like Uber, but for prompts.", "Revenue? We're pre-revenue. Strategically.", "Ship it. We'll fix it in prod." } },
	{ "TB2", "Brayden", "Growth Hacker", Color3.fromRGB(70, 90, 110), {
		"Let's 10x this, then 10x it again.", "I put 'AI-powered' on the landing page. Conversions up 400%.", "Have you tried adding RAG to it?", "Our churn is low because nobody can find the cancel button." } },
	{ "TB3", "Kyle", "Head of Vibes", Color3.fromRGB(240, 120, 40), {
		"The vibes are immaculate. The code is... vibes.", "Our vector DB has, like, so many dimensions.", "Retrieval augmented? More like retrieval AUGMENTED.", "Kombucha is a business expense." } },
	{ "TB4", "Tanner", "10x Engineer", Color3.fromRGB(40, 40, 60), {
		"Every tool is an MCP server if you believe hard enough.", "I don't write code. I prompt the thing that writes the code.", "My context window is bigger than yours.", "LGTM. Merging to main. On a Friday." } },
	{ "TB5", "Jaxon", "Chief AGI Officer", Color3.fromRGB(90, 60, 140), {
		"We're training on the entire internet. And the group chat.", "Benchmarks are up. Don't ask which ones.", "Our GPUs run so hot we heat the whole street.", "Synthetic data is just data with confidence." } },
	{ "TB6", "Rocco", "Visionary", Color3.fromRGB(220, 220, 225), {
		"I see a future where the hot tub has a context window.", "Ring the gong every time we raise. So, hourly.", "Superintelligence by Q3. Q4 latest. Q1 definitely.", "We're not a wrapper. We're a lifestyle." } },
	{ "TB7", "Blaze", "Founder Mode", Color3.fromRGB(20, 20, 24), {
		"Founder mode means I approve every pixel.", "Helipad's for investor meetings. Investors only fly in.", "IPO first, product second. That's the playbook.", "Bro, ring the bell. RING THE BELL." } },
}
for _, t in techBros do
	table.insert(NPCs, { id = t[1], name = t[2], course = t[3], shirt = t[4], skin = TECH, lines = t[5], techBro = true })
end

local byId = {}
for _, n in ipairs(NPCs) do
	byId[n.id] = n
end
NPCs.ById = byId

return NPCs
