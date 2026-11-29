-- Player save data: gold, cleared stages, skills + credits, owned items, tycoon purchases.
-- (Upgrades holds legacy gold-upgrade tiers; they are refunded once and zeroed on load.)
-- Saves with DataStoreService when available; if loading fails (e.g. Studio without API access)
-- the session runs on default data and never saves, so real saves can't be overwritten.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local Items = require(Config.Items)
local Upgrades = require(Config.Upgrades)
local Stages = require(Config.Stages)
local Skills = require(Config.Skills)

local function stageCredits(stageId: string): number
	for _, s in Stages do
		if s.id == stageId then
			return s.credits or (if s.kind == "Boss" then 2 else 1)
		end
	end
	return 0
end

local DataService = {}

local STORE_NAME = "MVBClimb_v1"
local AUTOSAVE_INTERVAL = 90

local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore(STORE_NAME)
end)

type Profile = { data: { [string]: any }, canSave: boolean }
local profiles: { [Player]: Profile } = {}

local changedEvent = Instance.new("BindableEvent")
DataService.Changed = changedEvent.Event -- (player)

local function defaultData()
	local items = {}
	for id, item in Items.Items do
		if item.starter then
			items[id] = true
		end
	end
	return {
		Gold = 0,
		Cleared = {},
		Upgrades = { Health = 0, Speed = 0, Damage = 0 },
		Items = items,
		Tycoon = {},
		Startup = { Purchases = {}, Round = 0, Spent = 0, Total = 0 }, -- AI startup tycoon progress
		Skills = {},
		Credits = 0,
		CreditsBought = 0,
		CreditGrants = {},
	}
end

local function reconcile(data, template)
	for k, v in template do
		if data[k] == nil then
			data[k] = if typeof(v) == "table" then table.clone(v) else v
		elseif typeof(v) == "table" and typeof(data[k]) == "table" then
			reconcile(data[k], v)
		end
	end
end

local function key(player: Player)
	return "p_" .. player.UserId
end

-- Number of skill-tree skills learned (gates later stages).
function DataService.GetSkillCount(player: Player): number
	local profile = profiles[player]
	if not profile then
		return 0
	end
	local n = 0
	for _ in profile.data.Skills do
		n += 1
	end
	return n
end

-- Mirror data onto leaderstats + player attributes so clients can read it.
function DataService.Refresh(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local data = profile.data
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		(ls:FindFirstChild("Gold") :: IntValue).Value = data.Gold
	end
	player:SetAttribute("Gold", data.Gold)
	player:SetAttribute("SkillCount", DataService.GetSkillCount(player))
	for id in data.Cleared do
		player:SetAttribute("Cleared_" .. id, true)
	end
	player:SetAttribute("Credits", data.Credits)
	player:SetAttribute("CreditsBought", data.CreditsBought)
	local list, ult = {}, nil
	for id in data.Skills do
		table.insert(list, id)
		local n = Skills.ById[id]
		if n and n.ultimate then
			ult = n.ultimate
		end
	end
	table.sort(list)
	player:SetAttribute("SkillList", table.concat(list, ","))
	player:SetAttribute("Ultimate", ult)
	changedEvent:Fire(player)
end

function DataService.Get(player: Player): { [string]: any }?
	local profile = profiles[player]
	return profile and profile.data
end

-- Yields until the player's data is loaded (or they leave).
function DataService.WaitFor(player: Player): { [string]: any }?
	while player.Parent and not profiles[player] do
		task.wait(0.1)
	end
	return DataService.Get(player)
end

function DataService.AddGold(player: Player, amount: number)
	local data = DataService.Get(player)
	if not data then
		return
	end
	data.Gold = math.max(0, math.floor(data.Gold + amount))
	DataService.Refresh(player)
end

function DataService.TrySpend(player: Player, cost: number): boolean
	local data = DataService.Get(player)
	if not data or data.Gold < cost then
		return false
	end
	data.Gold -= cost
	DataService.Refresh(player)
	return true
end

-- Returns true the first time a stage is cleared.
function DataService.MarkCleared(player: Player, stageId: string): boolean
	local data = DataService.Get(player)
	if not data then
		return false
	end
	local first = not data.Cleared[stageId]
	data.Cleared[stageId] = true
	if not data.CreditGrants[stageId] then
		data.CreditGrants[stageId] = true
		data.Credits += stageCredits(stageId)
	end
	DataService.Refresh(player)
	return first
end

local function save(player: Player)
	local profile = profiles[player]
	if not profile or not profile.canSave or not store then
		return
	end
	local ok, err = pcall(function()
		(store :: DataStore):SetAsync(key(player), profile.data, { player.UserId })
	end)
	if not ok then
		warn("[DataService] save failed for", player.Name, err)
	end
end

local function load(player: Player)
	local data = nil
	local canSave = false
	if store then
		local ok, result = pcall(function()
			return (store :: DataStore):GetAsync(key(player))
		end)
		if ok then
			data = result
			canSave = true
		else
			warn("[DataService] couldn't load data (progress won't save this session):", result)
		end
	end
	if typeof(data) ~= "table" then
		data = defaultData()
	else
		reconcile(data, defaultData())
	end
	-- saves from before the skill tree replaced gold upgrades: refund every tier bought, once
	if not data.UpgradesRefunded then
		data.UpgradesRefunded = true
		local refund = 0
		for stat, cfg in Upgrades.Stats do
			for t = 1, data.Upgrades[stat] or 0 do
				refund += cfg.costs[t] or 0
			end
			data.Upgrades[stat] = 0
		end
		data.Gold += refund
		if refund > 0 then
			task.delay(3, function()
				if player.Parent then
					require(script.Parent.Notify).Send(player, string.format("Upgrades were replaced by the skill tree: %d gold refunded", refund), Color3.fromRGB(255, 215, 80), "big")
				end
			end)
		end
	end
	-- saves from before the skill tree: hand out credits for stages already cleared
	for stageId in data.Cleared do
		if not data.CreditGrants[stageId] then
			data.CreditGrants[stageId] = true
			data.Credits += stageCredits(stageId)
		end
	end
	if not player.Parent then
		return
	end

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local gold = Instance.new("IntValue")
	gold.Name = "Gold"
	gold.Parent = ls
	ls.Parent = player

	profiles[player] = { data = data, canSave = canSave }
	DataService.Refresh(player)
end

function DataService.Init()
	Players.PlayerAdded:Connect(load)
	for _, p in Players:GetPlayers() do
		task.spawn(load, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player)
		profiles[player] = nil
	end)
	game:BindToClose(function()
		for _, p in Players:GetPlayers() do
			task.spawn(save, p)
		end
		task.wait(2)
	end)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for _, p in Players:GetPlayers() do
				task.spawn(save, p)
			end
		end
	end)
end

return DataService
