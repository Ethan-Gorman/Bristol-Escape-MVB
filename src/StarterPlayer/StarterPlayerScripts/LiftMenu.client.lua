-- Lift level menu: opens when the player uses a prompt tagged "LiftMenuPrompt".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Stages = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Stages"))
local LiftGo = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("LiftGo") :: RemoteEvent

local BG = Color3.fromRGB(18, 21, 32)
local PANEL = Color3.fromRGB(28, 32, 46)
local WHITE = Color3.new(1, 1, 1)

local function corner(o, r) local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, r or 10) c.Parent = o end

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

local gui = Instance.new("ScreenGui")
gui.Name = "LiftMenu"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local overlay = Instance.new("Frame")
overlay.Size = UDim2.fromScale(1, 1)
overlay.BackgroundColor3 = Color3.new(0, 0, 0)
overlay.BackgroundTransparency = 0.5
overlay.Parent = gui

local win = Instance.new("Frame")
win.AnchorPoint = Vector2.new(0.5, 0.5)
win.Position = UDim2.fromScale(0.5, 0.5)
win.Size = UDim2.new(0.9, 0, 0, 0)
win.AutomaticSize = Enum.AutomaticSize.Y
win.BackgroundColor3 = BG
win.Parent = overlay
corner(win, 14)
local sc = Instance.new("UISizeConstraint") sc.MaxSize = Vector2.new(420, 600) sc.Parent = win
local pad = Instance.new("UIPadding")
for _, k in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do (pad :: any)[k] = UDim.new(0, 14) end
pad.Parent = win
local list = Instance.new("UIListLayout") list.Padding = UDim.new(0, 8) list.SortOrder = Enum.SortOrder.LayoutOrder list.Parent = win

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 30)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextColor3 = WHITE
title.TextSize = 22
title.Text = "LIFT - SELECT LEVEL"
title.LayoutOrder = 0
title.Parent = win

local rows = Instance.new("Frame")
rows.Size = UDim2.new(1, 0, 0, 0)
rows.AutomaticSize = Enum.AutomaticSize.Y
rows.BackgroundTransparency = 1
rows.LayoutOrder = 1
rows.Parent = win
local rl = Instance.new("UIListLayout") rl.Padding = UDim.new(0, 6) rl.SortOrder = Enum.SortOrder.LayoutOrder rl.Parent = rows

local close = Instance.new("TextButton")
close.Size = UDim2.new(1, 0, 0, 36)
close.BackgroundColor3 = Color3.fromRGB(70, 74, 90)
close.Font = Enum.Font.GothamBold
close.TextColor3 = WHITE
close.TextSize = 16
close.Text = "Close"
close.LayoutOrder = 2
close.Parent = win
corner(close, 8)

local function hide() gui.Enabled = false end
close.Activated:Connect(hide)

local function build()
	for _, c in rows:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end
	for i, s in Stages do
		local reason = lockReason(i)
		local done = player:GetAttribute("Cleared_" .. s.id)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, 0, 0, 54)
		b.LayoutOrder = i
		b.AutoButtonColor = reason == nil
		b.BackgroundColor3 = if reason then PANEL else (if s.kind == "Boss" then Color3.fromRGB(120, 40, 40) else Color3.fromRGB(45, 90, 160))
		b.Font = Enum.Font.GothamBold
		b.TextColor3 = if reason then Color3.fromRGB(150, 150, 160) else WHITE
		b.TextSize = 16
		b.TextWrapped = true
		b.RichText = true
		local status = if reason then ("<font size='13'>Locked - " .. reason .. "</font>") elseif done then "<font size='13'>Cleared</font>" else "<font size='13'>Go</font>"
		b.Text = s.title .. ": " .. s.name .. "\n" .. status
		b.Parent = rows
		corner(b, 8)
		b.Activated:Connect(function()
			if lockReason(i) then return end
			LiftGo:FireServer(s.id)
			hide()
		end)
	end
end

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if CollectionService:HasTag(prompt, "LiftMenuPrompt") then
		build()
		gui.Enabled = true
	end
end)
UserInputService.InputBegan:Connect(function(input)
	if gui.Enabled and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then hide() end
end)
