-- Character stats: base values plus the skill tree, applied to the Humanoid on every spawn.
-- (The old Health/Speed/Damage gold upgrades were replaced by the skill tree; see DataService migration.)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local SkillService = require(script.Parent.SkillService)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)

local UpgradeService = {}

-- base (tier 0) value of Health / Speed / Damage
function UpgradeService.GetStat(_player: Player, stat: string): number
	return Upgrades.Stats[stat].values[1]
end

-- refill = true restores health to the new max (on spawn / after buying).
function UpgradeService.Apply(player: Player, refill: boolean?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	-- DataService.Changed is deferred, so drop the cached stats here to pick up just-bought buffs
	SkillService.Invalidate(player)
	local skills = SkillService.GetStats(player)
	hum.MaxHealth = math.floor(UpgradeService.GetStat(player, "Health") * (1 + skills.hp) + 0.5)
	if refill then
		hum.Health = hum.MaxHealth
	end
	player:SetAttribute("StaminaMult", 1 + skills.stamina)
	local base = UpgradeService.GetStat(player, "Speed") + (player:GetAttribute("SpeedBoost") or 0)
		+ skills.speed + SkillService.SpeedMod(player)
	hum.WalkSpeed = base
	-- the client Movement script scales this for jog / sprint / crawl
	player:SetAttribute("BaseWalkSpeed", base)
	player:SetAttribute("DamageMultiplier", UpgradeService.GetStat(player, "Damage"))
end

local function hookCharacter(player: Player)
	player.CharacterAdded:Connect(function(char)
		char:WaitForChild("Humanoid", 10)
		DataService.WaitFor(player)
		player:SetAttribute("SpeedBoost", 0)
		UpgradeService.Apply(player, true)
	end)
	if player.Character then
		task.spawn(function()
			DataService.WaitFor(player)
			UpgradeService.Apply(player, true)
		end)
	end
end

function UpgradeService.Init()
	Players.PlayerAdded:Connect(hookCharacter)
	for _, p in Players:GetPlayers() do
		hookCharacter(p)
	end
end

return UpgradeService
