-- Client HUD: gold/power/stats panel, toasts + big banners, boss health bar,
-- and per-player text on lift prompts.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Stages = require(Config:WaitForChild("Stages"))
local Notify = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify")

-- UI ----------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "HUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 8)
	c.Parent = parent
end

local function text(parent, props)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextXAlignment = Enum.TextXAlignment.Left
	for k, v in props do
		t[k] = v
	end
	t.Parent = parent
	return t
end

local panel = Instance.new("Frame")
panel.Name = "Stats"
panel.Position = UDim2.new(0, 12, 0, 12)
panel.Size = UDim2.fromOffset(230, 92)
panel.BackgroundColor3 = Color3.fromRGB(20, 24, 36)
panel.BackgroundTransparency = 0.2
panel.Parent = gui
corner(panel, 10)
local pad = Instance.new("UIPadding")
pad.PaddingLeft = UDim.new(0, 12)
pad.PaddingTop = UDim.new(0, 8)
pad.Parent = panel
local goldLabel = text(panel, { Size = UDim2.new(1, -12, 0, 30), TextSize = 26, TextColor3 = Color3.fromRGB(255, 215, 80), Text = "0 gold" })
local powerLabel = text(panel, { Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, -12, 0, 20), TextSize = 16, Text = "Skills 0" })
local statLabel = text(panel, { Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, -12, 0, 20), TextSize = 13, TextColor3 = Color3.fromRGB(180, 190, 210), Text = "" })

local toastList = Instance.new("Frame")
toastList.Name = "Toasts"
toastList.AnchorPoint = Vector2.new(0.5, 1)
toastList.Position = UDim2.new(0.5, 0, 1, -110)
toastList.Size = UDim2.new(0.9, 0, 0, 160)
toastList.BackgroundTransparency = 1
toastList.Parent = gui
local layout = Instance.new("UIListLayout")
layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.Padding = UDim.new(0, 4)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = toastList

local banner = text(gui, {
	Name = "Banner",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.3),
	Size = UDim2.new(0.9, 0, 0, 60),
	TextScaled = true,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextStrokeTransparency = 0.2,
	TextTransparency = 1,
	TextStrokeColor3 = Color3.new(0, 0, 0),
})
local bannerConstraint = Instance.new("UITextSizeConstraint")
bannerConstraint.MaxTextSize = 48
bannerConstraint.Parent = banner

local bossFrame = Instance.new("Frame")
bossFrame.Name = "BossBar"
bossFrame.AnchorPoint = Vector2.new(0.5, 0)
bossFrame.Position = UDim2.new(0.5, 0, 0, 12)
bossFrame.Size = UDim2.new(0.5, 0, 0, 46)
bossFrame.BackgroundTransparency = 1
bossFrame.Visible = false
bossFrame.Parent = gui
local bossConstraint = Instance.new("UISizeConstraint")
bossConstraint.MinSize = Vector2.new(260, 46)
bossConstraint.MaxSize = Vector2.new(560, 46)
bossConstraint.Parent = bossFrame
local bossName = text(bossFrame, { Size = UDim2.new(1, 0, 0, 20), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.3 })
local barBack = Instance.new("Frame")
barBack.Position = UDim2.fromOffset(0, 24)
barBack.Size = UDim2.new(1, 0, 0, 18)
barBack.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
barBack.Parent = bossFrame
corner(barBack, 6)
local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(1, 1)
barFill.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
barFill.Parent = barBack
corner(barFill, 6)
local barText = text(barBack, { Size = UDim2.fromScale(1, 1), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2 })

-- Notifications -------------------------------------------------------------
local toastOrder = 0
local function toast(msg: string, color: Color3)
	toastOrder += 1
	local t = text(toastList, {
		Size = UDim2.fromOffset(0, 30),
		AutomaticSize = Enum.AutomaticSize.X,
		TextSize = 18,
		TextColor3 = color,
		Text = msg,
		BackgroundTransparency = 0.25,
		BackgroundColor3 = Color3.fromRGB(20, 24, 36),
		LayoutOrder = toastOrder,
	})
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, 12)
	p.PaddingRight = UDim.new(0, 12)
	p.Parent = t
	corner(t, 8)
	task.delay(3.5, function()
		local tw = TweenService:Create(t, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		t:Destroy()
	end)
	local kids = {}
	for _, c in toastList:GetChildren() do
		if c:IsA("TextLabel") then
			table.insert(kids, c)
		end
	end
	if #kids > 4 then
		table.sort(kids, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		kids[1]:Destroy()
	end
end

local bannerToken = 0
local function showBanner(msg: string, color: Color3)
	bannerToken += 1
	local token = bannerToken
	banner.Text = msg
	banner.TextColor3 = color
	banner.TextTransparency = 0
	banner.TextStrokeTransparency = 0.2
	banner.Size = UDim2.new(0.9, 0, 0, 80)
	TweenService:Create(banner, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.new(0.9, 0, 0, 60) }):Play()
	task.delay(2.8, function()
		if token == bannerToken then
			TweenService:Create(banner, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

-- server-requested pushes (trolls, boss knockback); the client owns its character's physics
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Impulse").OnClientEvent:Connect(function(velocity: Vector3)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if root and hum then
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
		root.AssemblyLinearVelocity = velocity
	end
end)

Notify.OnClientEvent:Connect(function(msg: string, color: Color3, style: string?)
	if style == "big" then
		showBanner(msg, color)
	else
		toast(msg, color)
	end
end)

-- Stats + prompt text ---------------------------------------------------
local function lockReason(index: number): string?
	local s = Stages[index]
	if index > 1 and not player:GetAttribute("Cleared_" .. Stages[index - 1].id) then
		return "Clear " .. Stages[index - 1].title .. " first"
	end
	if (player:GetAttribute("SkillCount") or 0) < s.requiresSkills then
		return string.format("Needs %d skills", s.requiresSkills)
	end
	return nil
end

local function refresh()
	goldLabel.Text = string.format("%d gold", player:GetAttribute("Gold") or 0)
	powerLabel.Text = string.format("Skills %d    Credits %d", player:GetAttribute("SkillCount") or 0, player:GetAttribute("Credits") or 0)
	local ult = player:GetAttribute("Ultimate")
	statLabel.Text = if ult then "Major: " .. tostring(ult) .. "  (Q)" else "No major yet - press K"
	local indexById = {}
	for i, s in Stages do
		indexById[s.id] = i
	end
	for _, prompt in CollectionService:GetTagged("LiftPrompt") do
		local id = prompt.Parent and prompt.Parent:GetAttribute("Stage")
		local i = id and indexById[id]
		if i then
			local s = Stages[i]
			local reason = lockReason(i)
			local done = player:GetAttribute("Cleared_" .. s.id)
			prompt.ObjectText = s.title .. ": " .. s.name .. (if done then " (cleared)" else "")
			prompt.ActionText = if reason then "Locked - " .. reason else "Take lift"
		end
	end
end

player.AttributeChanged:Connect(refresh)
refresh()

-- Boss bar -------------------------------------------------------------------
local activeBosses = workspace:WaitForChild("ActiveBosses", 30)
RunService.Heartbeat:Connect(function()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local shown = false
	if root and activeBosses then
		for _, boss in activeBosses:GetChildren() do
			local hum = boss:FindFirstChildOfClass("Humanoid")
			local center = boss:GetAttribute("ArenaCenter")
			local radius = boss:GetAttribute("ArenaRadius") or 70
			if hum and center and (root.Position - center).Magnitude < radius + 40 then
				shown = true
				local frac = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
				barFill.Size = UDim2.fromScale(frac, 1)
				barFill.BackgroundColor3 = if boss:GetAttribute("Phase") == 2 then Color3.fromRGB(255, 90, 30) else Color3.fromRGB(220, 60, 60)
				local role = boss:GetAttribute("Role")
				bossName.Text = (boss:GetAttribute("Nickname") or boss.Name) .. (if role then "  -  " .. role else "")
				barText.Text = string.format("%d / %d", math.ceil(hum.Health), hum.MaxHealth)
				break
			end
		end
	end
	bossFrame.Visible = shown
end)
