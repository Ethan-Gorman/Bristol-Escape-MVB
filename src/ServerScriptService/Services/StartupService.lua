-- AI Startup Quarter: 8 racing tycoon towers (one per player), cloned from ServerStorage.StartupTemplate.
-- Progress lives in data.Startup = { Purchases, Round, Spent (this round), Total (all rounds) } and is restored
-- on whichever plot you claim.
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local Notify = require(script.Parent.Notify)
local ItemService = require(script.Parent.ItemService)
local StageService = require(script.Parent.StageService)
local UpgradeService = require(script.Parent.UpgradeService)
local TY = require(ReplicatedStorage.Shared.Config.Tycoon)
local Startups = require(ReplicatedStorage.Shared.Config.Startups)

local fx = ReplicatedStorage.Remotes.StartupFX :: RemoteEvent
local rng = Random.new()

local StartupService = {}

type Plot = {
	index: number,
	model: Model,
	tower: Model,
	company: any,
	owner: Player?,
	pending: number,
	generation: number,
	open: boolean,
	streak: number,
	lastBuy: number,
	nextVC: number,
}
local plots: { Plot } = {}
local dropsFolder: Folder

local function money(n: number): string
	n = math.floor(n)
	if n >= 1e9 then
		return string.format("$%.2fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("$%.2fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("$%.1fK", n / 1e3)
	end
	return "$" .. n
end
StartupService.Money = money

-- show/hide a model (remembers each part's original transparency/collision)
local function setVisible(inst: Instance, visible: boolean)
	local list = inst:GetDescendants()
	table.insert(list, inst)
	for _, d in list do
		if d:IsA("BasePart") then
			if d:GetAttribute("BaseT") == nil then
				d:SetAttribute("BaseT", d.Transparency)
				d:SetAttribute("BaseC", d.CanCollide)
				d:SetAttribute("BaseQ", d.CanQuery)
			end
			d.Transparency = if visible then d:GetAttribute("BaseT") else 1
			d.CanCollide = if visible then d:GetAttribute("BaseC") else false
			d.CanQuery = if visible then d:GetAttribute("BaseQ") else false
			d.CanTouch = visible
		elseif d:IsA("BillboardGui") or d:IsA("ProximityPrompt") or d:IsA("PointLight") then
			d.Enabled = visible
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = if visible then Enum.HumanoidDisplayDistanceType.Viewer else Enum.HumanoidDisplayDistanceType.None
		end
	end
end

local function dataOf(plot: Plot)
	local d = plot.owner and DataService.Get(plot.owner)
	return d and d.Startup
end

local function owns(plot: Plot, id: string): boolean
	local s = dataOf(plot)
	return s ~= nil and s.Purchases[id] == true
end

local function plotOf(player: Player): Plot?
	for _, p in plots do
		if p.owner == player then
			return p
		end
	end
	return nil
end
StartupService.PlotOf = plotOf

local function multiplier(plot: Plot): number
	local s = dataOf(plot)
	if not s then
		return 1
	end
	local m = 1 + TY.RoundBonus * s.Round
	for id in s.Purchases do
		local b = TY.ById[id]
		if b and b.mult then
			m *= b.mult
		end
	end
	if plot.owner and (plot.owner:GetAttribute("HypeUntil") or 0) > workspace:GetServerTimeNow() then
		m *= 1 + 0.1 * plot.streak
	end
	return m
end

-- gold per second from droppers + passive income, after multipliers
local function currentRate(plot: Plot, passiveOnly: boolean?): number
	local s = dataOf(plot)
	if not s then
		return 0
	end
	local base = 0
	for id in s.Purchases do
		local b = TY.ById[id]
		if b and b.rate and (not passiveOnly or b.kind ~= "Dropper") then
			base += b.rate
		end
	end
	return base * multiplier(plot)
end

local function updatePending(plot: Plot)
	local pad = plot.tower.Shell.Level0.CollectPad
	local gui = pad:FindFirstChild("PendingGui")
	if gui then
		(gui:FindFirstChild("Text") :: TextLabel).Text = money(plot.pending)
	end
	plot.model:SetAttribute("Pending", plot.pending)
end

local function updateLabel(plot: Plot)
	local door = plot.tower.Shell.Level0.OwnerDoor
	local t = door.CompanyLabel.Text :: TextLabel
	local s = dataOf(plot)
	if plot.owner and s then
		t.Text = string.format("%s\n%s  |  %s", plot.company.name, plot.owner.DisplayName, TY.RoundName(s.Round))
	else
		t.Text = plot.company.name .. "\nTOUCH THE DOOR TO FOUND IT"
	end
	-- valuation counts everything ever invested (survives raising new rounds), boosted by the round bonus
	local valuation = if s then math.floor((s.Total or 0) * (1 + TY.RoundBonus * s.Round)) else 0
	plot.model:SetAttribute("Company", plot.company.name)
	plot.model:SetAttribute("OwnerName", if plot.owner then plot.owner.DisplayName else "")
	plot.model:SetAttribute("Valuation", valuation)
	plot.model:SetAttribute("Round", if s then s.Round else 0)
	plot.model:SetAttribute("Accent", plot.company.accent)
	door.Color = if plot.open then Color3.fromRGB(60, 255, 120) else Color3.fromRGB(255, 60, 80)
	local toggle = door:FindFirstChild("Toggle") :: ProximityPrompt
	toggle.Enabled = plot.owner ~= nil
	toggle.ActionText = if plot.open then "Lock to employees" else "Open to visitors"
end

local function available(plot: Plot, b): boolean
	if not plot.owner or owns(plot, b.id) then
		return false
	end
	for _, r in TY.Requirements(b) do
		if not owns(plot, r) then
			return false
		end
	end
	return true
end

local function refreshPads(plot: Plot)
	for _, pad in plot.tower.Pads:GetChildren() do
		local b = TY.ById[pad.Name]
		setVisible(pad, b ~= nil and available(plot, b))
	end
end

local function startDropper(plot: Plot, b)
	local m = plot.tower.Items:FindFirstChild(b.id)
	local spout = m and m:FindFirstChild("Spout") :: BasePart?
	if not spout then
		return
	end
	local gen = plot.generation
	task.spawn(function()
		task.wait(rng:NextNumber(0, TY.DropInterval))
		while plot.generation == gen do
			local drop = Instance.new("Part")
			drop.Name = "Token"
			drop.Size = Vector3.new(1.1, 1.1, 1.1)
			drop.Color = plot.company.accent
			drop.Material = Enum.Material.Neon
			drop.CFrame = spout.CFrame * CFrame.new(0, -1.3, 0)
			drop.CanQuery = false
			drop:SetAttribute("Value", b.rate * TY.DropInterval)
			drop:SetAttribute("Plot", plot.index)
			drop.Parent = dropsFolder
			drop:SetNetworkOwner(nil)
			Debris:AddItem(drop, 14)
			task.wait(TY.DropInterval)
		end
	end)
end

local function activate(plot: Plot, b)
	local m = plot.tower.Items:FindFirstChild(b.id)
	if m then
		setVisible(m, true)
	end
	if b.kind == "Dropper" then
		startDropper(plot, b)
	elseif b.kind == "Floor" then
		setVisible(plot.tower.Shell["Level" .. b.reveals], true)
	end
end

local function resetTower(plot: Plot)
	plot.generation += 1
	plot.pending = 0
	plot.streak = 0
	for _, m in plot.tower.Items:GetChildren() do
		setVisible(m, false)
	end
	for L = 1, 6 do
		setVisible(plot.tower.Shell["Level" .. L], false)
	end
	for _, d in dropsFolder:GetChildren() do
		if d:GetAttribute("Plot") == plot.index then
			d:Destroy()
		end
	end
	updatePending(plot)
end

local function restore(plot: Plot)
	local s = dataOf(plot)
	if not s then
		return
	end
	for _, b in TY.Buttons do
		if s.Purchases[b.id] then
			activate(plot, b)
		end
	end
	refreshPads(plot)
	updateLabel(plot)
end

local function broadcast(text: string, color: Color3, big: boolean?)
	for _, p in Players:GetPlayers() do
		Notify.Send(p, text, color, if big then "big" else nil)
	end
end

function StartupService.Claim(player: Player, plot: Plot)
	if plot.owner or plotOf(player) then
		return
	end
	if not DataService.Get(player) then
		return
	end
	plot.owner = player
	plot.open = false
	plot.streak = 0
	plot.nextVC = os.clock() + rng:NextNumber(TY.VCEvery[1], TY.VCEvery[2])
	resetTower(plot)
	player:SetAttribute("StartupPlot", plot.index)
	restore(plot)
	Notify.Send(player, "YOU FOUNDED " .. string.upper(plot.company.name) .. "!", plot.company.accent, "big")
	Notify.Send(player, plot.company.slogan .. " - step on the glowing pads to build your empire", plot.company.accent)
	fx:FireClient(player, "claim", { company = plot.company.name })
end

local function release(plot: Plot)
	if plot.owner then
		plot.owner:SetAttribute("StartupPlot", nil)
	end
	plot.owner = nil
	plot.open = false
	resetTower(plot)
	refreshPads(plot)
	updateLabel(plot)
end

local buyDebounce: { [Player]: { [string]: number } } = {}
function StartupService.Buy(player: Player, plot: Plot, id: string, force: boolean?): boolean
	local b = TY.ById[id]
	local s = dataOf(plot)
	if plot.owner ~= player or not b or not s or not available(plot, b) then
		return false
	end
	if not force and not DataService.TrySpend(player, b.cost) then
		local map = buyDebounce[player] or {}
		buyDebounce[player] = map
		if (map[id] or 0) < os.clock() then
			map[id] = os.clock() + 2
			Notify.Error(player, string.format("%s costs %s - go collect your token money!", b.name, money(b.cost)))
		end
		return false
	end

	if b.kind == "Raise" then
		-- rebirth into the next funding round
		s.Round += 1
		s.Purchases = {}
		s.Spent = 0
		DataService.Refresh(player)
		UpgradeService.Apply(player, false) -- tycoon buffs reset with the tower
		resetTower(plot)
		refreshPads(plot)
		updateLabel(plot)
		broadcast(string.format("%s RAISED THEIR %s! (+%d%% income forever)", string.upper(plot.company.name), string.upper(TY.RoundName(s.Round)), math.floor(TY.RoundBonus * s.Round * 100)), plot.company.accent, true)
		fx:FireClient(player, "raise", { round = TY.RoundName(s.Round) })
		return true
	end

	s.Purchases[id] = true
	s.Spent += b.cost
	s.Total = (s.Total or 0) + b.cost
	DataService.Refresh(player)
	activate(plot, b)
	if b.buff then
		UpgradeService.Apply(player, false) -- personal buffs (HP/speed) take effect right away
	end

	-- hype streak: keep buying to keep the hype train going
	local now = os.clock()
	plot.streak = if now - plot.lastBuy <= TY.HypeWindow then math.min(TY.HypeMax, plot.streak + 1) else 1
	plot.lastBuy = now
	player:SetAttribute("HypeStreak", plot.streak)
	player:SetAttribute("HypeUntil", workspace:GetServerTimeNow() + TY.HypeWindow)

	if b.kind == "WeaponGiver" then
		if not ItemService.Grant(player, b.item) then
			ItemService.GiveTool(player, b.item)
		end
	elseif b.kind == "Floor" then
		broadcast(string.format("%s just unlocked the %s!", plot.company.name, TY.Levels[b.reveals]), plot.company.accent)
	elseif b.kind == "IPO" then
		local payout = TY.IPOPayout * (s.Round + 1)
		DataService.AddGold(player, payout)
		local d = DataService.Get(player)
		if d then
			d.Credits += TY.IPOCredits
			DataService.Refresh(player)
		end
		broadcast(string.format("DING DING DING! %s JUST WENT PUBLIC! (%s)", string.upper(plot.company.name), player.DisplayName), plot.company.accent, true)
		Notify.Send(player, string.format("IPO payout: %s + %d skill credits. Raise the next round on the roof!", money(payout), TY.IPOCredits), Color3.fromRGB(255, 215, 60))
	end
	refreshPads(plot)
	updateLabel(plot)
	local pad = plot.tower.Pads:FindFirstChild(id) :: BasePart?
	fx:FireClient(player, b.kind == "Floor" and "floor" or b.kind == "IPO" and "ipo" or "purchase", {
		name = b.name,
		cost = b.cost,
		position = if pad then pad.Position else nil,
		level = if b.reveals then TY.Levels[b.reveals] else nil,
		streak = plot.streak,
		buzz = Startups.Buzzwords[rng:NextInteger(1, #Startups.Buzzwords)],
		effect = TY.EffectText(b),
	})
	return true
end

function StartupService.Collect(player: Player, plot: Plot)
	if plot.owner ~= player or plot.pending < 1 then
		return
	end
	local amount = math.floor(plot.pending)
	plot.pending -= amount
	updatePending(plot)
	DataService.AddGold(player, amount)
	fx:FireClient(player, "collect", { amount = amount })
end

local function spawnVC(plot: Plot)
	local origin = plot.model.PrimaryPart.CFrame
	local pad = Instance.new("Part")
	pad.Name = "VCPad"
	pad.Anchored = true
	pad.CanCollide = false
	pad.Size = Vector3.new(5, 0.5, 5)
	pad.Material = Enum.Material.Neon
	pad.Color = Color3.fromRGB(255, 215, 60)
	pad.CFrame = origin * CFrame.new(rng:NextNumber(-12, 12), 0.4, 25)
	local bonus = math.max(50, math.floor(currentRate(plot) * TY.VCSeconds))
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(240, 60)
	bb.StudsOffset = Vector3.new(0, 4, 0)
	bb.MaxDistance = 200
	bb.AlwaysOnTop = true
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextScaled = true
	t.Font = Enum.Font.GothamBlack
	t.Text = "VC WANTS IN!\n" .. money(bonus)
	t.TextColor3 = Color3.fromRGB(255, 215, 60)
	t.TextStrokeTransparency = 0
	t.Parent = bb
	bb.Parent = pad
	pad.Parent = plot.tower
	TweenService:Create(pad, TweenInfo.new(1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Size = Vector3.new(6, 0.5, 6) }):Play()
	local taken = false
	pad.Touched:Connect(function(hit)
		local player = StageService.PlayerFromHit(hit)
		if taken or not player or player ~= plot.owner then
			return
		end
		taken = true
		plot.pending += bonus
		updatePending(plot)
		Notify.Send(player, "A VC just wired you " .. money(bonus) .. " for 'AI'!", Color3.fromRGB(255, 215, 60), "big")
		fx:FireClient(player, "vc", { amount = bonus, position = pad.Position })
		pad:Destroy()
	end)
	if plot.owner then
		Notify.Send(plot.owner, "A VC wants in! Grab the gold pad outside your door in 15s", Color3.fromRGB(255, 215, 60))
	end
	Debris:AddItem(pad, 15)
end

local doorDebounce: { [Player]: number } = {}
local function setupPlot(model: Model, company)
	local tower = ServerStorage.StartupTemplate:Clone()
	tower.Name = "Tower"
	tower:PivotTo(model.PrimaryPart.CFrame)
	local plot: Plot = {
		index = model:GetAttribute("Index"), model = model, tower = tower, company = company, owner = nil,
		pending = 0, generation = 0, open = false, streak = 0, lastBuy = 0, nextVC = math.huge,
	}
	-- company colours
	for _, d in tower:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == "Accent" or d:GetAttribute("Accent")) then
			d.Color = company.accent
		end
	end
	for _, d in model:GetChildren() do
		if d.Name == "AccentBorder" then
			d.Color = company.accent
		end
	end
	local label = tower.Shell.Level0.OwnerDoor.CompanyLabel.Text :: TextLabel
	label.TextColor3 = company.accent
	tower.Parent = model

	-- conveyors run toward their collector
	for _, lv in tower.Shell:GetChildren() do
		local belt = lv:FindFirstChild("Conveyor") :: BasePart?
		local col = lv:FindFirstChild("Collector") :: BasePart?
		if belt and col then
			local dir = belt.CFrame.RightVector * math.sign(belt.CFrame.RightVector:Dot(col.Position - belt.Position))
			belt.AssemblyLinearVelocity = dir * TY.ConveyorSpeed
			col.Touched:Connect(function(hit)
				if hit.Name == "Token" and hit:GetAttribute("Plot") == plot.index and hit.Parent then
					local v = (hit:GetAttribute("Value") or 0) * multiplier(plot)
					hit:Destroy()
					if plot.owner then
						plot.pending += v
					end
				end
			end)
		end
	end

	-- buy pads
	for _, pad in tower.Pads:GetChildren() do
		pad.Touched:Connect(function(hit)
			local player = StageService.PlayerFromHit(hit)
			if player and player == plot.owner and pad.Transparency < 1 then
				StartupService.Buy(player, plot, pad.Name)
			end
		end)
	end
	-- weapon givers re-equip owned weapons
	for _, d in tower.Items:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("GiveItem") then
			d.Touched:Connect(function(hit)
				local player = StageService.PlayerFromHit(hit)
				local data = player and DataService.Get(player)
				if player and data and data.Items[d:GetAttribute("GiveItem")] then
					ItemService.GiveTool(player, d:GetAttribute("GiveItem"))
				end
			end)
		end
	end
	-- collect pad
	tower.Shell.Level0.CollectPad.Touched:Connect(function(hit)
		local player = StageService.PlayerFromHit(hit)
		if player then
			StartupService.Collect(player, plot)
		end
	end)
	-- badge door: claim an empty startup, or bounce non-employees
	local door = tower.Shell.Level0.OwnerDoor :: BasePart
	door.Touched:Connect(function(hit)
		local player = StageService.PlayerFromHit(hit)
		if not player then
			return
		end
		if not plot.owner then
			StartupService.Claim(player, plot)
			return
		end
		if player == plot.owner or plot.open then
			return
		end
		if (doorDebounce[player] or 0) > os.clock() then
			return
		end
		doorDebounce[player] = os.clock() + 1
		local out = door.CFrame * CFrame.new(0, 0, 6)
		local char = player.Character
		if char then
			char:PivotTo(CFrame.new(out.Position.X, door.Position.Y - 3, out.Position.Z) * CFrame.Angles(0, math.atan2(-door.CFrame.LookVector.X, -door.CFrame.LookVector.Z), 0))
		end
		StageService.Push(player, door.CFrame.LookVector * -50 + Vector3.new(0, 30, 0))
		Notify.Error(player, "No badge, no entry. " .. plot.company.name .. " employees only.")
	end)
	;(door:FindFirstChild("Toggle") :: ProximityPrompt).Triggered:Connect(function(player)
		if player ~= plot.owner then
			Notify.Error(player, "Only the founder can change the door.")
			return
		end
		plot.open = not plot.open
		updateLabel(plot)
	end)

	table.insert(plots, plot)
	release(plot)
end

-- Studio test helper (Main's DebugHook)
function StartupService.DebugAction(player: Player, action: string, arg: any)
	local plot = plotOf(player)
	if action == "claim" then
		local target = plots[tonumber(arg) or 1]
		if plot and plot ~= target then
			release(plot)
		end
		StartupService.Claim(player, target)
		return target.company.name
	elseif not plot then
		return "no plot"
	elseif action == "buy" then
		return StartupService.Buy(player, plot, arg)
	elseif action == "buyAll" then
		-- force-buy (free) everything up to and including `arg` (an id), in config order
		local n = 0
		for _, b in TY.Buttons do
			if StartupService.Buy(player, plot, b.id, true) then
				n += 1
			end
			if b.id == arg then
				break
			end
		end
		return n
	elseif action == "collect" then
		StartupService.Collect(player, plot)
		return plot.pending
	elseif action == "rate" then
		return currentRate(plot)
	elseif action == "state" then
		local s = dataOf(plot)
		local n = 0
		for _ in s.Purchases do
			n += 1
		end
		return string.format("%s owned=%d round=%d spent=%d pending=%.1f rate=%.2f/s mult=%.2f streak=%d", plot.company.name, n, s.Round, s.Spent, plot.pending, currentRate(plot), multiplier(plot), plot.streak)
	end
	return nil
end

function StartupService.Init()
	dropsFolder = Instance.new("Folder")
	dropsFolder.Name = "Drops"
	dropsFolder.Parent = workspace.StartupQuarter
	local models = workspace.StartupQuarter.Plots:GetChildren()
	table.sort(models, function(a, b)
		return (a:GetAttribute("Index") or 0) < (b:GetAttribute("Index") or 0)
	end)
	for i, model in models do
		setupPlot(model, Startups[i])
		task.wait()
	end
	-- passive income, VC events, live valuation
	task.spawn(function()
		while true do
			task.wait(1)
			for _, plot in plots do
				if plot.owner then
					plot.pending += currentRate(plot, true)
					updatePending(plot)
					if os.clock() >= plot.nextVC then
						plot.nextVC = os.clock() + rng:NextNumber(TY.VCEvery[1], TY.VCEvery[2])
						spawnVC(plot)
					end
					if (plot.owner:GetAttribute("HypeUntil") or 0) <= workspace:GetServerTimeNow() and plot.streak > 0 then
						plot.streak = 0
						plot.owner:SetAttribute("HypeStreak", 0)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local plot = plotOf(player)
		if plot then
			release(plot)
		end
		buyDebounce[player] = nil
		doorDebounce[player] = nil
	end)
end

return StartupService
