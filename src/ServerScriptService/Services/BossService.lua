-- Boss fights: spawn from ServerStorage.Bosses, chase the nearest player in the arena,
-- telegraphed slams, and a projectile volley in phase 2. Rewards everyone who dealt damage.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StageService = require(script.Parent.StageService)
local ItemService = require(script.Parent.ItemService)
local Notify = require(script.Parent.Notify)
local SkillService = require(script.Parent.SkillService)
local Stages = require(ReplicatedStorage.Shared.Config.Stages)
local Bosses = require(ReplicatedStorage.Shared.Config.Bosses)

local BossService = {}

local activeFolder = workspace:FindFirstChild("ActiveBosses") or Instance.new("Folder")
activeFolder.Name = "ActiveBosses"
activeFolder.Parent = workspace

type Fight = {
	bossId: string,
	stageId: string,
	cfg: any,
	area: Folder,
	center: Vector3,
	radius: number,
	active: boolean,
	model: Model?,
	damageBy: { [Player]: number },
	generation: number,
}
local fights: { [string]: Fight } = {}

local function rootOf(player: Player): (BasePart?, Humanoid?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum and root and hum.Health > 0 then
		return root, hum
	end
	return nil, nil
end

local function fightersIn(fight: Fight): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		local root = rootOf(p)
		if root then
			local d = root.Position - fight.center
			if Vector3.new(d.X, 0, d.Z).Magnitude <= fight.radius and math.abs(d.Y) < 60 then
				table.insert(list, p)
			end
		end
	end
	return list
end

local function telegraph(position: Vector3, radius: number, duration: number)
	local ring = Instance.new("Part")
	ring.Name = "SlamWarning"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 50, 50)
	ring.Transparency = 0.7
	ring.Size = Vector3.new(0.2, radius * 2, radius * 2)
	ring.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace
	TweenService:Create(ring, TweenInfo.new(duration), { Transparency = 0.25 }):Play()
	task.delay(duration + 0.15, function()
		ring:Destroy()
	end)
end

local function slam(fight: Fight, model: Model, hum: Humanoid, root: BasePart)
	local cfg = fight.cfg
	local speed = hum.WalkSpeed
	hum.WalkSpeed = 0
	local groundY = fight.center.Y + 0.15
	local pos = Vector3.new(root.Position.X, groundY, root.Position.Z)
	telegraph(pos, cfg.slamRadius, cfg.slamWindup)
	task.wait(cfg.slamWindup)
	if not fight.active or fight.model ~= model or hum.Health <= 0 then
		return
	end
	hum.Jump = true
	for _, p in fightersIn(fight) do
		local proot, phum = rootOf(p)
		if proot and phum then
			local d = proot.Position - pos
			if Vector3.new(d.X, 0, d.Z).Magnitude <= cfg.slamRadius and d.Y < 8 then
				if SkillService.DamagePlayer(p, cfg.slamDamage, "slam") then
					local flat = Vector3.new(d.X, 0, d.Z)
					local away = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(1, 0, 0)
					StageService.Push(p, away * 60 + Vector3.new(0, 40, 0))
				end
			end
		end
	end
	task.wait(0.3)
	if hum.Health > 0 then
		hum.WalkSpeed = speed
	end
end

local function volley(fight: Fight, model: Model, root: BasePart)
	local cfg = fight.cfg
	local targets = fightersIn(fight)
	if #targets == 0 then
		return
	end
	for i = 1, cfg.volleyCount do
		if not fight.active or fight.model ~= model then
			return
		end
		local target = targets[(i - 1) % #targets + 1]
		local troot = rootOf(target)
		if troot then
			local origin = root.Position + Vector3.new(0, 4, 0)
			-- slight spread so it can be dodged
			local aim = troot.Position + Vector3.new(math.random(-4, 4), 0, math.random(-4, 4))
			local dir = (aim - origin).Unit
			local ball = Instance.new("Part")
			ball.Name = "BossProjectile"
			ball.Shape = Enum.PartType.Ball
			ball.Size = Vector3.new(2.2, 2.2, 2.2)
			ball.Material = Enum.Material.Neon
			ball.Color = Color3.fromRGB(255, 120, 40)
			ball.Anchored = true
			ball.CanCollide = false
			ball.CanQuery = false
			ball.Position = origin
			ball.Parent = workspace
			local born = os.clock()
			local conn
			conn = RunService.Heartbeat:Connect(function(dt)
				ball.Position += dir * cfg.volleySpeed * dt
				local done = os.clock() - born > 3
				for _, p in fightersIn(fight) do
					local proot, phum = rootOf(p)
					if proot and phum and (proot.Position - ball.Position).Magnitude < 3 then
						SkillService.DamagePlayer(p, cfg.volleyDamage, "proj")
						done = true
						break
					end
				end
				if done then
					conn:Disconnect()
					ball:Destroy()
				end
			end)
		end
		task.wait(0.25)
	end
end

local function endFight(fight: Fight)
	fight.active = false
	fight.generation += 1
	if fight.model then
		fight.model:Destroy()
		fight.model = nil
	end
	fight.damageBy = {}
end

local function onDefeated(fight: Fight)
	local nickname = fight.cfg.nickname
	local winners = {}
	for p in fight.damageBy do
		if p.Parent then
			table.insert(winners, p)
		end
	end
	for _, p in fightersIn(fight) do
		Notify.Send(p, nickname .. " has been defeated!", Color3.fromRGB(80, 255, 140), "big")
	end
	for _, p in winners do
		StageService.CompleteStage(p, fight.stageId)
	end
	task.wait(4)
	endFight(fight)
	for _, p in winners do
		if StageService.GetCurrentStage(p) == fight.stageId then
			StageService.ReturnToFoyer(p)
		end
	end
end

local function runAI(fight: Fight, model: Model, hum: Humanoid, root: BasePart)
	local cfg = fight.cfg
	local gen = fight.generation
	local phase = 1
	local lastContact = 0
	local nextSlam = os.clock() + 3
	local nextVolley = math.huge
	local emptySince: number? = nil
	while fight.generation == gen and hum.Health > 0 do
		local now = os.clock()
		local fighters = fightersIn(fight)
		if #fighters == 0 then
			emptySince = emptySince or now
			if now - (emptySince :: number) > 4 then
				endFight(fight) -- everyone died or left: reset
				return
			end
		else
			emptySince = nil
			-- nearest target
			local best, bestDist = nil, math.huge
			for _, p in fighters do
				local proot = rootOf(p)
				if proot then
					local d = (proot.Position - root.Position).Magnitude
					if d < bestDist then
						best, bestDist = p, d
					end
				end
			end
			local troot, thum = rootOf(best)
			if troot and thum then
				hum:MoveTo(troot.Position)
				if bestDist <= cfg.contactRange and now - lastContact >= cfg.contactCooldown then
					lastContact = now
					SkillService.DamagePlayer(best, cfg.contactDamage, "contact")
				end
			end
			-- slide tackles (Five-a-Side skill)
			for _, p in fighters do
				local tackle = SkillService.TrySlideTackle(p, root)
				if tackle then
					hum:TakeDamage(tackle)
					fight.damageBy[p] = (fight.damageBy[p] or 0) + tackle
				end
			end
			-- phase 2
			if phase == 1 and hum.Health / hum.MaxHealth <= cfg.phase2At then
				phase = 2
				hum.WalkSpeed = cfg.phase2WalkSpeed
				nextVolley = now + 1.5
				model:SetAttribute("Phase", 2)
				local hl = model:FindFirstChildOfClass("Highlight")
				if hl then
					hl.FillColor = Color3.fromRGB(255, 40, 40)
					hl.FillTransparency = 0.6
				end
				for _, p in fighters do
					Notify.Send(p, cfg.nickname .. " is ENRAGED!", Color3.fromRGB(255, 80, 80), "big")
				end
			end
			if now >= nextSlam then
				nextSlam = now + cfg.slamWindup + (if phase == 2 then cfg.phase2SlamEvery else cfg.slamEvery)
				task.spawn(slam, fight, model, hum, root)
			end
			if now >= nextVolley then
				nextVolley = now + cfg.volleyEvery
				task.spawn(volley, fight, model, root)
			end
		end
		task.wait(0.1)
	end
end

function BossService.StartFight(player: Player, bossId: string)
	local fight = fights[bossId]
	if not fight then
		return
	end
	if StageService.GetCurrentStage(player) ~= fight.stageId then
		Notify.Error(player, "Take the lift to get here properly!")
		return
	end
	if fight.active then
		Notify.Error(player, "The fight is already on!")
		return
	end
	local template = ServerStorage.Bosses:FindFirstChild(fight.cfg.template)
	if not template then
		warn("[BossService] missing template", fight.cfg.template)
		return
	end
	fight.active = true
	fight.generation += 1
	fight.damageBy = {}

	local model = template:Clone() :: Model
	model.Name = bossId
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	hum.MaxHealth = fight.cfg.maxHealth
	hum.Health = fight.cfg.maxHealth
	hum.WalkSpeed = fight.cfg.walkSpeed
	hum.DisplayName = fight.cfg.nickname
	model:SetAttribute("Nickname", fight.cfg.nickname)
	model:SetAttribute("Role", fight.cfg.role)
	model:SetAttribute("ArenaCenter", fight.center)
	model:SetAttribute("ArenaRadius", fight.radius)
	model:SetAttribute("HitRadius", 4)
	model:SetAttribute("Phase", 1)
	local spawnPart = fight.area:FindFirstChild("BossSpawn") :: BasePart
	model:PivotTo(spawnPart.CFrame)
	model.Parent = activeFolder
	root:SetNetworkOwner(nil)
	CollectionService:AddTag(model, "Enemy")
	fight.model = model

	hum.Died:Connect(function()
		if fight.model == model then
			onDefeated(fight)
		end
	end)
	for _, p in fightersIn(fight) do
		Notify.Send(p, string.format("%s, the %s, approaches!", fight.cfg.nickname, fight.cfg.role or "Boss"), Color3.fromRGB(255, 120, 80), "big")
	end
	task.spawn(runAI, fight, model, hum, root)
end

function BossService.Init()
	for _, stage in Stages do
		if stage.kind == "Boss" and stage.boss then
			local area = workspace.Stages:FindFirstChild(stage.area)
			local cfg = Bosses[stage.boss]
			if area and cfg then
				local centerPart = area:FindFirstChild("ArenaCenter") :: BasePart
				fights[stage.boss] = {
					bossId = stage.boss,
					stageId = stage.id,
					cfg = cfg,
					area = area,
					center = centerPart.Position,
					radius = centerPart:GetAttribute("Radius") or 70,
					active = false,
					model = nil,
					damageBy = {},
					generation = 0,
				}
				-- keep projector screen in sync with the configured nickname
				local screen = area:FindFirstChild("ProjectorScreen")
				local sg = screen and screen:FindFirstChildOfClass("SurfaceGui")
				if sg then
					(sg:FindFirstChild("Text") :: TextLabel).Text = string.upper(cfg.nickname) .. "\n" .. (cfg.role or "")
				end
			end
		end
	end
	ItemService.EnemyDamaged:Connect(function(model, player, amount)
		for _, fight in fights do
			if fight.model == model then
				fight.damageBy[player] = (fight.damageBy[player] or 0) + amount
			end
		end
	end)
	for _, prompt in CollectionService:GetTagged("BossStartPrompt") do
		prompt.Triggered:Connect(function(player)
			BossService.StartFight(player, prompt:GetAttribute("Boss"))
		end)
	end
end

return BossService
