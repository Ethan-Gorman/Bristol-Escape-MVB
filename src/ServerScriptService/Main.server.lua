-- Boots all server services in dependency order.
local Services = script.Parent.Services

local order = {
	"DataService",
	"SkillService",
	"StageService",
	"UpgradeService",
	"ItemService",
	"ChestService",
	"StartupService",
	"BossService",
	"MovementService",
}

for _, name in order do
	local module = require(Services[name])
	if module.Init then
		local ok, err = pcall(module.Init)
		if not ok then
			warn("[Main] " .. name .. ".Init failed: " .. tostring(err))
		end
	end
end
print("[Main] MVB Climb server ready")

-- Studio-only test hook: lets tooling drive the live services (never exists in a real server).
if game:GetService("RunService"):IsStudio() then
	local S = function(n)
		return require(Services[n])
	end
	local hook = Instance.new("BindableFunction")
	hook.Name = "DebugHook"
	hook.OnInvoke = function(cmd: string, ...)
		local p = game:GetService("Players"):GetPlayers()[1]
		local args = { ... }
		if cmd == "state" then
			local d = S("DataService").Get(p)
			return game:GetService("HttpService"):JSONEncode(d)
		elseif cmd == "gold" then
			S("DataService").AddGold(p, args[1])
		elseif cmd == "enter" then
			return S("StageService").EnterStage(p, args[1])
		elseif cmd == "complete" then
			S("StageService").CompleteStage(p, args[1])
		elseif cmd == "chest" then
			S("ChestService").Open(p, args[1])
		elseif cmd == "rolls" then
			local counts = {}
			for _ = 1, args[2] do
				local _, rarity = S("ChestService").Roll(args[1])
				counts[rarity] = (counts[rarity] or 0) + 1
			end
			return game:GetService("HttpService"):JSONEncode(counts)
		elseif cmd == "boss" then
			S("BossService").StartFight(p, args[1])
		elseif cmd == "startup" then
			-- args: action ("claim" | "buy" | "buyAll" | "collect" | "state" | "rate"), arg?
			return S("StartupService").DebugAction(p, args[1], args[2])
		elseif cmd == "skill" then
			-- args: action ("learn" | "buyCredit" | "respec" | "ult" | "stats"), id?
			local SkillService = S("SkillService")
			if args[1] == "ult" then
				SkillService.UseUltimate(p)
				return true
			elseif args[1] == "stats" then
				return game:GetService("HttpService"):JSONEncode(SkillService.GetStats(p))
			elseif args[1] == "credits" then
				local d = S("DataService").Get(p)
				d.Credits += args[2]
				S("DataService").Refresh(p)
				return d.Credits
			end
			local SkillAction = { learn = SkillService.Learn, buyCredit = SkillService.BuyCredit, respec = SkillService.Respec }
			local ok, msg = SkillAction[args[1]](p, args[2])
			return tostring(ok) .. ": " .. tostring(msg)
		elseif cmd == "stage" then
			return S("StageService").GetCurrentStage(p)
		end
		return true
	end
	hook.Parent = game:GetService("ServerStorage")
end
