-- Builds weapon/utility Tools from Config.Items, gives owned items on spawn,
-- and resolves weapon hits on the server (range, facing and cooldown checks).
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local UpgradeService = require(script.Parent.UpgradeService)
local Notify = require(script.Parent.Notify)
local SkillService = require(script.Parent.SkillService)
local Items = require(ReplicatedStorage.Shared.Config.Items)

local ItemService = {}

local enemyDamaged = Instance.new("BindableEvent")
ItemService.EnemyDamaged = enemyDamaged.Event -- (enemyModel, player, amount)

local cooldowns: { [Player]: { [string]: number } } = {}

local function onCooldown(player: Player, itemId: string, duration: number): boolean
	local map = cooldowns[player]
	if not map then
		map = {}
		cooldowns[player] = map
	end
	local now = os.clock()
	if (map[itemId] or 0) > now then
		return true
	end
	map[itemId] = now + duration
	return false
end

local function getRemaining(player: Player, itemId: string): number
	local map = cooldowns[player]
	return math.max(0, (map and map[itemId] or 0) - os.clock())
end

local function swing(player: Player, tool: Tool, itemId: string, item)
	if onCooldown(player, itemId, item.cooldown * SkillService.CooldownMult(player)) then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end
	-- default Animate script plays its slash animation when it sees this
	local anim = Instance.new("StringValue")
	anim.Name = "toolanim"
	anim.Value = "Slash"
	anim.Parent = tool

	local damage = item.damage * (player:GetAttribute("DamageMultiplier") or 1)
	for _, enemy in CollectionService:GetTagged("Enemy") do
		local ehum = enemy:FindFirstChildOfClass("Humanoid")
		local eroot = enemy:FindFirstChild("HumanoidRootPart") :: BasePart?
		if ehum and eroot and ehum.Health > 0 then
			local offset = eroot.Position - root.Position
			local flat = Vector3.new(offset.X, 0, offset.Z)
			local reach = item.range + SkillService.RangeBonus(player) + (enemy:GetAttribute("HitRadius") or 2)
			if flat.Magnitude <= reach and math.abs(offset.Y) < 20 then
				local facing = flat.Magnitude < 4 or root.CFrame.LookVector:Dot(flat.Unit) > 0.2
				if facing then
					local final, crit = SkillService.ModifyHit(player, enemy, damage)
					ehum:TakeDamage(final)
					enemyDamaged:Fire(enemy, player, final)
					SkillService.FloatText(
						eroot,
						(if crit then "CRIT " else "") .. math.floor(final),
						if crit then Color3.fromRGB(255, 215, 60) else Color3.new(1, 1, 1),
						crit
					)
					if item.echo then
						-- Recursion Blade: the hit calls itself once more
						local echoDamage = final * item.echo
						task.delay(0.25, function()
							if ehum.Parent and ehum.Health > 0 then
								ehum:TakeDamage(echoDamage)
								enemyDamaged:Fire(enemy, player, echoDamage)
								SkillService.FloatText(eroot, "ECHO " .. math.floor(echoDamage), Color3.fromRGB(80, 230, 255), false)
							end
						end)
					end
				end
			end
		end
	end
end

local function useUtility(player: Player, itemId: string, item)
	local remaining = getRemaining(player, itemId)
	if remaining > 0 then
		Notify.Error(player, string.format("%s recharging (%ds)", item.display, math.ceil(remaining)))
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	onCooldown(player, itemId, item.cooldown)
	if item.effect == "Speed" then
		player:SetAttribute("SpeedBoost", item.amount)
		UpgradeService.Apply(player, false)
		Notify.Send(player, string.format("+%d speed for %ds!", item.amount, item.duration), item.color)
		task.delay(item.duration, function()
			player:SetAttribute("SpeedBoost", 0)
			UpgradeService.Apply(player, false)
		end)
	elseif item.effect == "Heal" then
		hum.Health = math.min(hum.MaxHealth, hum.Health + item.amount)
		Notify.Send(player, string.format("+%d health", item.amount), item.color)
	end
end

function ItemService.BuildTool(itemId: string): Tool
	local item = Items.Items[itemId]
	local tool = Instance.new("Tool")
	tool.Name = item.display
	tool.CanBeDropped = false
	tool.ToolTip = item.rarity .. " " .. item.kind
	tool:SetAttribute("ItemId", itemId)
	tool:SetAttribute("Rarity", item.rarity)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = item.handleSize
	handle.Color = item.color
	handle.Material = Enum.Material.SmoothPlastic
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool
	-- extra model pieces welded to the handle
	for i, pd in item.parts or {} do
		local p = Instance.new("Part")
		p.Name = "Detail" .. i
		p.Size = pd.size
		p.Color = pd.color
		p.Material = pd.material or Enum.Material.SmoothPlastic
		if pd.shape then
			p.Shape = pd.shape
		end
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = handle.CFrame * pd.offset
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = p
		w.Parent = p
		p.Parent = tool
	end
	if Items.Rarities[item.rarity].order >= 3 then
		local glow = Instance.new("PointLight")
		glow.Color = Items.Rarities[item.rarity].color
		glow.Range = 8
		glow.Parent = handle
	end

	if item.kind == "Weapon" then
		-- hold by one end, pointing forward (classic sword grip)
		local half = item.handleSize.Z / 2 - 0.5
		tool.Grip = CFrame.new(0, 0, half, 0, 0, 1, 1, 0, 0, 0, 1, 0)
	end

	tool.Activated:Connect(function()
		local player = Players:GetPlayerFromCharacter(tool.Parent)
		if not player then
			return
		end
		if item.kind == "Weapon" then
			swing(player, tool, itemId, item)
		else
			useUtility(player, itemId, item)
		end
	end)
	return tool
end

local function giveTool(player: Player, itemId: string)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	for _, container in { backpack, player.Character } do
		if container then
			for _, t in container:GetChildren() do
				if t:IsA("Tool") and t:GetAttribute("ItemId") == itemId then
					return
				end
			end
		end
	end
	ItemService.BuildTool(itemId).Parent = backpack
end

-- Put an owned item's tool back in the backpack if it's missing (tycoon weapon givers).
ItemService.GiveTool = giveTool

-- Gives an item permanently. Returns false if already owned.
function ItemService.Grant(player: Player, itemId: string): boolean
	local data = DataService.Get(player)
	if not data or data.Items[itemId] then
		return false
	end
	data.Items[itemId] = true
	DataService.Refresh(player)
	giveTool(player, itemId)
	return true
end

local function giveAll(player: Player)
	local data = DataService.WaitFor(player)
	if not data then
		return
	end
	-- stable order so the hotbar layout is consistent
	local owned = {}
	for id in data.Items do
		if Items.Items[id] then
			table.insert(owned, id)
		end
	end
	table.sort(owned, function(a, b)
		local ra, rb = Items.Rarities[Items.Items[a].rarity].order, Items.Rarities[Items.Items[b].rarity].order
		if ra ~= rb then
			return ra < rb
		end
		return a < b
	end)
	for _, id in owned do
		giveTool(player, id)
	end
end

function ItemService.Init()
	local function hook(player: Player)
		player.CharacterAdded:Connect(function(char)
			char:WaitForChild("Humanoid", 10)
			giveAll(player)
		end)
		if player.Character then
			task.spawn(giveAll, player)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		cooldowns[p] = nil
	end)
end

return ItemService
