-- Degree Planner (skill tree): learning skills, buying credits, respec, ultimates,
-- and the combat hooks other services call (hit modifiers, boss damage to players, slide tackles).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local DataService = require(script.Parent.DataService)
local Notify = require(script.Parent.Notify)
local Skills = require(ReplicatedStorage.Shared.Config.Skills)
local Tycoon = require(ReplicatedStorage.Shared.Config.Tycoon)

local SkillService = {}

local KEYS = { "dmg", "crit", "critMult", "lifesteal", "dodge", "hp", "speed", "cdr", "range", "drSlam", "drProj", "drAll",
	"lowHpDmg", "fifthHit", "slideDmg", "slideHeal", "stamina", "regen" }

local rng = Random.new()
local baseCache: { [Player]: { [string]: number } } = {}
local ultKind: { [Player]: string } = {}
local ultUntil: { [Player]: number } = {}
local ultReady: { [Player]: number } = {}
local rallyUntil: { [Player]: number } = {}
local hangoverUntil: { [Player]: number } = {}
local hitCount: { [Player]: number } = {}
local slideCd: { [Player]: number } = {}

-- UpgradeService requires this module, so require it lazily to avoid a cycle
local function reapply(player: Player, refill: boolean?)
	require(script.Parent.UpgradeService).Apply(player, refill)
end

local function computeBase(player: Player)
	local s = {}
	for _, k in KEYS do
		s[k] = 0
	end
	local data = DataService.Get(player)
	if data then
		for id in data.Skills do
			local n = Skills.ById[id]
			if n then
				for k, v in n.effects do
					if k == "fifthHit" then
						s[k] = math.max(s[k], v)
					else
						s[k] += v
					end
				end
			end
		end
		-- AI startup purchases that buff the founder (tech bros, kombucha, helipad...)
		for id in (data.Startup and data.Startup.Purchases or {}) do
			local b = Tycoon.ById[id]
			if b and b.buff then
				for k, v in b.buff do
					if s[k] ~= nil then
						s[k] += v
					end
				end
			end
		end
	end
	baseCache[player] = s
	return s
end

function SkillService.Invalidate(player: Player)
	baseCache[player] = nil
end

function SkillService.ActiveUlt(player: Player): string?
	if ultKind[player] and (ultUntil[player] or 0) > os.clock() then
		return ultKind[player]
	end
	return nil
end

function SkillService.IsRallied(player: Player): boolean
	return (rallyUntil[player] or 0) > os.clock()
end

-- Owned skill effects plus any active ultimate / rally buffs.
function SkillService.GetStats(player: Player): { [string]: number }
	local s = table.clone(baseCache[player] or computeBase(player))
	local ult = SkillService.ActiveUlt(player)
	if ult == "NightOut" then
		s.allCrit = 1
		s.dodge += 0.35
		s.lifesteal = math.max(s.lifesteal * 2, 0.03)
	elseif ult == "Deadline" then
		s.dmg += 0.4
		s.cdr += 0.35
		s.bugs = 1
	elseif ult == "Rally" then
		s.slideMult = 3
	end
	if SkillService.IsRallied(player) then
		s.drAll += 0.4
	end
	return s
end

-- Temporary speed change from Captain's Rally (+6) or being Hungover (-5).
function SkillService.SpeedMod(player: Player): number
	local m = 0
	if SkillService.IsRallied(player) then
		m += 6
	end
	if (hangoverUntil[player] or 0) > os.clock() then
		m -= 5
	end
	return m
end

function SkillService.FloatText(part: BasePart, text: string, color: Color3, big: boolean?)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(if big then 140 else 90, if big then 44 else 30)
	bb.StudsOffset = Vector3.new(rng:NextNumber(-1.5, 1.5), 3, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 120
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextScaled = true
	t.Font = Enum.Font.GothamBlack
	t.Text = text
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.2
	t.Parent = bb
	bb.Adornee = part
	bb.Parent = part
	TweenService:Create(bb, TweenInfo.new(0.9), { StudsOffset = bb.StudsOffset + Vector3.new(0, 3, 0) }):Play()
	TweenService:Create(t, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(bb, 1)
end

local function heal(player: Player, fraction: number)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * fraction)
	end
end

-- Weapon hit on an enemy: returns final damage and whether it crit.
function SkillService.ModifyHit(player: Player, enemy: Model, baseDamage: number): (number, boolean)
	local s = SkillService.GetStats(player)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local lowHp = hum ~= nil and hum.Health / hum.MaxHealth < 0.35
	local dmg = baseDamage * (1 + s.dmg + (if lowHp then s.lowHpDmg else 0))
	hitCount[player] = (hitCount[player] or 0) + 1
	if s.fifthHit > 0 and hitCount[player] % 5 == 0 then
		dmg *= s.fifthHit
	end
	local crit = (s.allCrit or 0) > 0 or rng:NextNumber() < s.crit
	if crit then
		dmg *= 2 + s.critMult
	end
	local now = workspace:GetServerTimeNow()
	local bugs = if (enemy:GetAttribute("BugsUntil") or 0) > now then enemy:GetAttribute("Bugs") or 0 else 0
	dmg *= 1 + 0.03 * bugs
	if s.bugs then
		enemy:SetAttribute("Bugs", math.min(10, bugs + 1))
		enemy:SetAttribute("BugsUntil", now + 15)
	end
	if s.lifesteal > 0 then
		heal(player, s.lifesteal)
	end
	return dmg, crit
end

function SkillService.CooldownMult(player: Player): number
	return 1 - math.min(0.7, SkillService.GetStats(player).cdr)
end

function SkillService.RangeBonus(player: Player): number
	return SkillService.GetStats(player).range
end

-- Boss damage to a player, after dodge and damage reduction. kind: "contact" | "slam" | "proj".
-- Returns false if the hit was dodged.
function SkillService.DamagePlayer(player: Player, amount: number, kind: string): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false
	end
	local s = SkillService.GetStats(player)
	if s.dodge > 0 and rng:NextNumber() < math.min(s.dodge, 0.6) then
		local head = char:FindFirstChild("Head") :: BasePart?
		if head then
			SkillService.FloatText(head, "DODGE", Color3.fromRGB(235, 90, 170))
		end
		return false
	end
	local dr = s.drAll + (if kind == "slam" then s.drSlam elseif kind == "proj" then s.drProj else 0)
	hum:TakeDamage(amount * (1 - math.clamp(dr, 0, 0.75)))
	return true
end

-- Called by BossService each AI tick: a sliding player with Five-a-Side who reaches the boss tackles it.
function SkillService.TrySlideTackle(player: Player, bossRoot: BasePart): number?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or char:GetAttribute("Pose") ~= "slide" then
		return nil
	end
	local s = SkillService.GetStats(player)
	if s.slideDmg <= 0 or (slideCd[player] or 0) > os.clock() then
		return nil
	end
	if (root.Position - bossRoot.Position).Magnitude > 9 then
		return nil
	end
	slideCd[player] = os.clock() + 1
	local dmg = s.slideDmg * (1 + s.dmg) * (s.slideMult or 1)
	if s.slideHeal > 0 then
		heal(player, s.slideHeal)
	end
	SkillService.FloatText(bossRoot, "TACKLE " .. math.floor(dmg), Color3.fromRGB(90, 210, 120), true)
	return dmg
end

-- Ultimates ---------------------------------------------------------------------
local function ownedUlt(player: Player): string?
	local data = DataService.Get(player)
	if not data then
		return nil
	end
	for id in data.Skills do
		local n = Skills.ById[id]
		if n and n.ultimate then
			return n.ultimate
		end
	end
	return nil
end

local function aura(player: Player, color: Color3, duration: number)
	local char = player.Character
	if not char then
		return
	end
	local hl = Instance.new("Highlight")
	hl.Name = "UltAura"
	hl.FillColor = color
	hl.FillTransparency = 0.7
	hl.OutlineColor = color
	hl.Parent = char
	Debris:AddItem(hl, duration)
end

function SkillService.UseUltimate(player: Player)
	local ult = ownedUlt(player)
	if not ult then
		return
	end
	local now = os.clock()
	if (ultReady[player] or 0) > now then
		Notify.Error(player, string.format("Ultimate recharging (%ds)", math.ceil(ultReady[player] - now)))
		return
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	local dur, cd = Skills.UltimateDuration, Skills.UltimateCooldown
	ultReady[player] = now + cd
	ultKind[player] = ult
	ultUntil[player] = now + dur
	player:SetAttribute("UltActiveUntil", workspace:GetServerTimeNow() + dur)
	player:SetAttribute("UltReadyAt", workspace:GetServerTimeNow() + cd)
	local cfg = Skills.Ultimates[ult]
	Notify.Send(player, string.upper(cfg.name) .. "!", cfg.color, "big")
	aura(player, cfg.color, dur)

	if ult == "Rally" then
		local origin = player.Character and player.Character:GetPivot().Position
		for _, p in Players:GetPlayers() do
			local c = p.Character
			if origin and c and (c:GetPivot().Position - origin).Magnitude <= 40 then
				rallyUntil[p] = now + dur
				heal(p, 0.35)
				reapply(p, false)
				if p ~= player then
					aura(p, cfg.color, dur)
					Notify.Send(p, player.DisplayName .. " rallied the team!", cfg.color)
				end
				task.delay(dur + 0.05, reapply, p, false)
			end
		end
	elseif ult == "NightOut" then
		task.delay(dur, function()
			hangoverUntil[player] = os.clock() + 4
			reapply(player, false)
			Notify.Send(player, "Hungover... (slowed for 4s)", Color3.fromRGB(200, 160, 200))
			task.delay(4.05, reapply, player, false)
		end)
	end
end

-- Learning / credits / respec ----------------------------------------------------
function SkillService.Learn(player: Player, id: string): (boolean, string)
	local data = DataService.Get(player)
	if not data then
		return false, "Still loading"
	end
	local ok, why = Skills.CanLearn(data.Skills, id, data.Credits)
	if not ok then
		return false, why or "Can't learn that yet"
	end
	local n = Skills.ById[id]
	data.Credits -= n.cost
	data.Skills[id] = true
	SkillService.Invalidate(player)
	DataService.Refresh(player)
	reapply(player, false)
	if n.ultimate then
		-- the shared cooldown keeps running across a course change; show it correctly
		player:SetAttribute("UltReadyAt", workspace:GetServerTimeNow() + math.max(0, (ultReady[player] or 0) - os.clock()))
		return true, n.name .. " unlocked! Press Q to use it."
	end
	return true, "Learned " .. n.name
end

function SkillService.BuyCredit(player: Player): (boolean, string)
	local data = DataService.Get(player)
	if not data then
		return false, "Still loading"
	end
	local cost = Skills.CreditCost(data.CreditsBought)
	if not DataService.TrySpend(player, cost) then
		return false, string.format("A credit costs %d gold", cost)
	end
	data.CreditsBought += 1
	data.Credits += 1
	DataService.Refresh(player)
	return true, "+1 credit"
end

function SkillService.Respec(player: Player): (boolean, string)
	local data = DataService.Get(player)
	if not data then
		return false, "Still loading"
	end
	local refund = 0
	for id in data.Skills do
		local n = Skills.ById[id]
		refund += if n then n.cost else 0
	end
	if refund == 0 then
		return false, "Nothing to refund"
	end
	if not DataService.TrySpend(player, Skills.RespecCost) then
		return false, string.format("Changing course costs %d gold", Skills.RespecCost)
	end
	data.Skills = {}
	data.Credits += refund
	ultKind[player] = nil
	ultUntil[player] = nil
	SkillService.Invalidate(player)
	DataService.Refresh(player)
	reapply(player, false)
	return true, string.format("Course changed: %d credits refunded", refund)
end

function SkillService.Init()
	local remotes = ReplicatedStorage.Remotes
	;(remotes.SkillAction :: RemoteFunction).OnServerInvoke = function(player: Player, action: any, id: any)
		if action == "learn" and typeof(id) == "string" then
			return SkillService.Learn(player, id)
		elseif action == "buyCredit" then
			return SkillService.BuyCredit(player)
		elseif action == "respec" then
			return SkillService.Respec(player)
		end
		return false, "Unknown action"
	end
	;(remotes.UseUltimate :: RemoteEvent).OnServerEvent:Connect(function(player: Player)
		SkillService.UseUltimate(player)
	end)
	DataService.Changed:Connect(SkillService.Invalidate)
	-- Social Battery regen
	task.spawn(function()
		while true do
			task.wait(1)
			for _, p in Players:GetPlayers() do
				local s = baseCache[p] or (DataService.Get(p) and computeBase(p))
				if s and s.regen > 0 then
					heal(p, s.regen)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		for _, t in { baseCache, ultKind, ultUntil, ultReady, rallyUntil, hangoverUntil, hitCount, slideCd } do
			(t :: any)[p] = nil
		end
	end)
end

return SkillService
