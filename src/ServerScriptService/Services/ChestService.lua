-- Loot chests: spend gold, roll a rarity by weight, then a random item of that rarity.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local ItemService = require(script.Parent.ItemService)
local Notify = require(script.Parent.Notify)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Chests = require(ReplicatedStorage.Shared.Config.Chests)

local ChestService = {}

local rng = Random.new()

-- item ids by rarity, excluding starter items, sorted for stable rolls
local pools: { [string]: { string } } = {}
for id, item in Items.Items do
	if not item.starter then
		pools[item.rarity] = pools[item.rarity] or {}
		table.insert(pools[item.rarity], id)
	end
end
for _, pool in pools do
	table.sort(pool)
end

function ChestService.Roll(chestId: string, random: Random?): (string?, string?)
	local chest = Chests[chestId]
	if not chest then
		return nil, nil
	end
	local r = random or rng
	local total = 0
	local rarities = {}
	for rarity, weight in chest.weights do
		if pools[rarity] and #pools[rarity] > 0 then
			total += weight
			table.insert(rarities, rarity)
		end
	end
	table.sort(rarities, function(a, b)
		return Items.Rarities[a].order < Items.Rarities[b].order
	end)
	local pick = r:NextNumber() * total
	for _, rarity in rarities do
		pick -= chest.weights[rarity]
		if pick <= 0 then
			local pool = pools[rarity]
			return pool[r:NextInteger(1, #pool)], rarity
		end
	end
	local last = rarities[#rarities]
	return pools[last][1], last
end

function ChestService.Open(player: Player, chestId: string)
	local chest = Chests[chestId]
	local data = DataService.Get(player)
	if not chest or not data then
		return
	end
	if not DataService.TrySpend(player, chest.cost) then
		Notify.Error(player, string.format("%s costs %d gold (you have %d)", chest.display, chest.cost, data.Gold))
		return
	end
	local itemId, rarity = ChestService.Roll(chestId)
	if not itemId or not rarity then
		return
	end
	local item = Items.Items[itemId]
	local color = Items.Rarities[rarity].color
	if ItemService.Grant(player, itemId) then
		Notify.Send(player, string.format("%s!  %s", string.upper(rarity), item.display), color, "big")
	else
		local refund = math.floor(chest.cost * chest.duplicateRefund)
		DataService.AddGold(player, refund)
		Notify.Send(player, string.format("Duplicate %s %s  (+%d gold back)", rarity, item.display, refund), color, "big")
	end
end

function ChestService.Init()
	for _, prompt in CollectionService:GetTagged("ChestPrompt") do
		local chestId = prompt:GetAttribute("Chest")
		local chest = Chests[chestId]
		if chest then
			prompt.ObjectText = chest.display
			prompt.ActionText = string.format("Open (%d gold)", chest.cost)
		end
		prompt.Triggered:Connect(function(player)
			ChestService.Open(player, chestId)
		end)
	end
end

return ChestService
