-- Degree Planner UI (K) + ultimate button (Q).
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Skills = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Skills"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local SkillAction = Remotes:WaitForChild("SkillAction") :: RemoteFunction
local UseUltimate = Remotes:WaitForChild("UseUltimate") :: RemoteEvent

local BG = Color3.fromRGB(18, 21, 32)
local PANEL = Color3.fromRGB(28, 32, 46)
local DIM = Color3.fromRGB(70, 74, 90)
local WHITE = Color3.new(1, 1, 1)

local function corner(o: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = o
end
local function stroke(o: Instance, color: Color3, t: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = t
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = o
	return s
end
local function text(parent: Instance, props): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = WHITE
	t.TextWrapped = true
	for k, v in props do
		(t :: any)[k] = v
	end
	t.Parent = parent
	return t
end
local function button(parent: Instance, label: string, color: Color3, props): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = color
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = WHITE
	b.TextSize = 15
	b.Text = label
	for k, v in props do
		(b :: any)[k] = v
	end
	corner(b, 8)
	b.Parent = parent
	return b
end

-- State helpers -----------------------------------------------------------------
local function ownedSet(): { [string]: boolean }
	local set = {}
	for id in string.gmatch(player:GetAttribute("SkillList") or "", "[^,]+") do
		set[id] = true
	end
	return set
end
local function credits(): number
	return player:GetAttribute("Credits") or 0
end

-- Screen ---------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "DegreePlanner"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local openBtn = button(gui, "DEGREE PLANNER  (K)", Color3.fromRGB(60, 50, 110), {
	Position = UDim2.fromOffset(12, 232),
	Size = UDim2.fromOffset(230, 34),
})
local creditBadge = text(openBtn, {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 0),
	Size = UDim2.fromOffset(40, 22),
	BackgroundTransparency = 0,
	BackgroundColor3 = Color3.fromRGB(240, 200, 80),
	TextColor3 = BG,
	TextSize = 14,
	Text = "0",
})
corner(creditBadge, 11)

local overlay = Instance.new("Frame")
overlay.Name = "Overlay"
overlay.Size = UDim2.fromScale(1, 1)
overlay.BackgroundColor3 = Color3.new(0, 0, 0)
overlay.BackgroundTransparency = 0.45
overlay.Visible = false
overlay.Parent = gui

local window = Instance.new("Frame")
window.AnchorPoint = Vector2.new(0.5, 0.5)
window.Position = UDim2.fromScale(0.5, 0.5)
window.Size = UDim2.fromScale(0.94, 0.9)
window.BackgroundColor3 = BG
window.Parent = overlay
corner(window, 14)
local wsc = Instance.new("UISizeConstraint")
wsc.MaxSize = Vector2.new(980, 640)
wsc.Parent = window

text(window, {
	Position = UDim2.fromOffset(18, 10),
	Size = UDim2.new(1, -80, 0, 30),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextSize = 22,
	Text = "DEGREE PLANNER",
})
local closeBtn = button(window, "X", Color3.fromRGB(150, 50, 60), {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 10),
	Size = UDim2.fromOffset(34, 30),
})

-- tree canvas (square) on the left
local canvasHolder = Instance.new("Frame")
canvasHolder.BackgroundTransparency = 1
canvasHolder.Position = UDim2.fromOffset(12, 46)
canvasHolder.Size = UDim2.new(1, -300, 1, -58)
canvasHolder.Parent = window
local canvas = Instance.new("Frame")
canvas.AnchorPoint = Vector2.new(0.5, 0.5)
canvas.Position = UDim2.fromScale(0.5, 0.5)
canvas.Size = UDim2.fromScale(1, 1)
canvas.BackgroundColor3 = PANEL
canvas.Parent = canvasHolder
corner(canvas, 12)
local ar = Instance.new("UIAspectRatioConstraint")
ar.AspectRatio = 1
ar.Parent = canvas

-- info column on the right
local side = Instance.new("Frame")
side.AnchorPoint = Vector2.new(1, 0)
side.Position = UDim2.new(1, -12, 0, 46)
side.Size = UDim2.new(0, 270, 1, -58)
side.BackgroundColor3 = PANEL
side.Parent = window
corner(side, 12)
local pad = Instance.new("UIPadding")
pad.PaddingLeft = UDim.new(0, 12)
pad.PaddingRight = UDim.new(0, 12)
pad.PaddingTop = UDim.new(0, 10)
pad.Parent = side

local creditsLabel = text(side, { Size = UDim2.new(1, 0, 0, 26), TextSize = 18, TextColor3 = Color3.fromRGB(240, 200, 80), TextXAlignment = Enum.TextXAlignment.Left, Text = "Credits: 0" })
local nodeTitle = text(side, { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 26), TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, Text = "Pick a skill" })
local nodeBranch = text(side, { Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 18), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, Text = "" })
local nodeDesc = text(side, { Position = UDim2.fromOffset(0, 86), Size = UDim2.new(1, 0, 0, 96), TextSize = 14, Font = Enum.Font.Gotham, TextColor3 = Color3.fromRGB(205, 210, 225), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Text = "Three degrees, one major. Mix branches through the gold hybrid skills - but you can only take ONE ultimate." })
local nodeStatus = text(side, { Position = UDim2.fromOffset(0, 186), Size = UDim2.new(1, 0, 0, 36), TextSize = 13, TextColor3 = Color3.fromRGB(255, 150, 150), TextXAlignment = Enum.TextXAlignment.Left, Text = "" })
local learnBtn = button(side, "LEARN", Color3.fromRGB(60, 140, 80), { Position = UDim2.fromOffset(0, 226), Size = UDim2.new(1, 0, 0, 40), Visible = false })
local buyBtn = button(side, "Buy credit", Color3.fromRGB(150, 120, 40), { Position = UDim2.new(0, 0, 1, -98), Size = UDim2.new(1, 0, 0, 36) })
local respecBtn = button(side, "Change Course (respec)", Color3.fromRGB(110, 60, 70), { Position = UDim2.new(0, 0, 1, -54), Size = UDim2.new(1, 0, 0, 36) })
local resultLabel = text(side, { Position = UDim2.new(0, 0, 1, -132), Size = UDim2.new(1, 0, 0, 30), TextSize = 13, TextColor3 = Color3.fromRGB(180, 230, 180), Text = "" })

-- legend
local legendY = 280
for _, key in { "Degenerate", "LockedIn", "Sporty", "Hybrid" } do
	local b = Skills.Branches[key]
	local dot = Instance.new("Frame")
	dot.Position = UDim2.fromOffset(0, legendY + 4)
	dot.Size = UDim2.fromOffset(12, 12)
	dot.BackgroundColor3 = b.color
	dot.Parent = side
	corner(dot, 6)
	text(side, { Position = UDim2.fromOffset(18, legendY), Size = UDim2.new(1, -18, 0, 20), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, Text = b.display .. " - " .. b.blurb, Font = Enum.Font.Gotham, TextColor3 = Color3.fromRGB(200, 205, 220) })
	legendY += 24
end

-- Tree drawing ----------------------------------------------------------------
local function posOf(node): Vector2
	local a = math.rad(node.pos[1])
	return Vector2.new(0.5 + node.pos[2] * math.cos(a), 0.5 + node.pos[2] * math.sin(a))
end
local CENTER = Vector2.new(0.5, 0.5)

local lines: { { frame: Frame, from: string?, to: string } } = {}
local function line(a: Vector2, b: Vector2, toId: string, fromId: string?)
	local d = b - a
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale((a.X + b.X) / 2, (a.Y + b.Y) / 2)
	f.Size = UDim2.new(d.Magnitude, 0, 0, 4)
	f.Rotation = math.deg(math.atan2(d.Y, d.X))
	f.BorderSizePixel = 0
	f.BackgroundColor3 = DIM
	f.ZIndex = 1
	f.Parent = canvas
	table.insert(lines, { frame = f, from = fromId, to = toId })
end

for _, n in Skills.Nodes do
	local p = posOf(n)
	if not n.requires and not n.requiresAny then
		line(CENTER, p, n.id, nil)
	end
	for _, r in n.requires or {} do
		line(posOf(Skills.ById[r]), p, n.id, r)
	end
	for _, r in n.requiresAny or {} do
		line(posOf(Skills.ById[r]), p, n.id, r)
	end
end

local centerDot = text(canvas, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.1, 0.1),
	BackgroundTransparency = 0,
	BackgroundColor3 = Color3.fromRGB(240, 240, 245),
	TextColor3 = BG,
	TextScaled = true,
	Text = "FRESHER",
	ZIndex = 3,
})
corner(centerDot, 100)

-- branch titles near each ultimate
for key, angle in { Degenerate = 150, LockedIn = -90, Sporty = 30 } do
	local b = Skills.Branches[key]
	local a = math.rad(angle)
	local tpos = Vector2.new(0.5 + 0.47 * math.cos(a), 0.5 + 0.47 * math.sin(a) + (if angle == -90 then 0.065 else -0.065))
	text(canvas, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(tpos.X, tpos.Y), Size = UDim2.fromScale(0.3, 0.04), TextScaled = true, TextColor3 = b.color, Text = string.upper(b.display), ZIndex = 2 })
end

local selected: string? = nil
local refresh: () -> ()
local nodeButtons: { [string]: { btn: TextButton, stroke: UIStroke } } = {}
for _, n in Skills.Nodes do
	local p = posOf(n)
	local size = if n.ultimate then 0.105 else 0.078
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.fromScale(p.X, p.Y)
	b.Size = UDim2.fromScale(size, size)
	b.BackgroundColor3 = PANEL
	b.Font = Enum.Font.GothamBlack
	b.TextScaled = true
	b.TextColor3 = WHITE
	b.Text = n.short
	b.ZIndex = 3
	b.AutoButtonColor = true
	b.Parent = canvas
	corner(b, 100)
	local tp = Instance.new("UIPadding")
	tp.PaddingLeft = UDim.new(0.18, 0)
	tp.PaddingRight = UDim.new(0.18, 0)
	tp.PaddingTop = UDim.new(0.22, 0)
	tp.PaddingBottom = UDim.new(0.22, 0)
	tp.Parent = b
	local s = stroke(b, DIM, 2)
	nodeButtons[n.id] = { btn = b, stroke = s }
	b.MouseButton1Click:Connect(function()
		selected = n.id
		resultLabel.Text = ""
		refresh()
	end)
end

-- Refresh ---------------------------------------------------------------------
local pulse = 0
function refresh()
	local owned = ownedSet()
	local c = credits()
	creditsLabel.Text = string.format("Credits: %d    Gold: %d", c, player:GetAttribute("Gold") or 0)
	creditBadge.Text = tostring(c)
	creditBadge.Visible = c > 0
	buyBtn.Text = string.format("Buy a credit (%d gold)", Skills.CreditCost(player:GetAttribute("CreditsBought") or 0))
	respecBtn.Text = string.format("Change Course - refund all (%d gold)", Skills.RespecCost)

	for id, ui in nodeButtons do
		local n = Skills.ById[id]
		local color = Skills.Branches[n.branch].color
		local canLearn = Skills.CanLearn(owned, id, math.huge)
		if owned[id] then
			ui.btn.BackgroundColor3 = color
			ui.btn.TextColor3 = BG
			ui.stroke.Color = WHITE
			ui.stroke.Thickness = 2
		elseif canLearn then
			ui.btn.BackgroundColor3 = PANEL
			ui.btn.TextColor3 = color
			ui.stroke.Color = color
			ui.stroke.Thickness = 3
		else
			ui.btn.BackgroundColor3 = Color3.fromRGB(38, 40, 52)
			ui.btn.TextColor3 = DIM
			ui.stroke.Color = DIM
			ui.stroke.Thickness = 2
		end
		if id == selected then
			ui.stroke.Color = Color3.fromRGB(255, 255, 255)
			ui.stroke.Thickness = 4
		end
	end
	for _, l in lines do
		local lit = owned[l.to] and (l.from == nil or owned[l.from])
		l.frame.BackgroundColor3 = if lit then Skills.Branches[Skills.ById[l.to].branch].color else DIM
	end

	if selected then
		local n = Skills.ById[selected]
		local b = Skills.Branches[n.branch]
		nodeTitle.Text = n.name
		nodeBranch.Text = string.format("%s  -  %d credit%s", b.display, n.cost, if n.cost == 1 then "" else "s")
		nodeBranch.TextColor3 = b.color
		nodeDesc.Text = n.desc
		if owned[selected] then
			nodeStatus.Text = "Learned"
			nodeStatus.TextColor3 = Color3.fromRGB(150, 230, 150)
			learnBtn.Visible = false
		else
			local ok, why = Skills.CanLearn(owned, selected, c)
			nodeStatus.Text = if ok then "" else (why or "")
			nodeStatus.TextColor3 = Color3.fromRGB(255, 150, 150)
			learnBtn.Visible = true
			learnBtn.Active = ok
			learnBtn.AutoButtonColor = ok
			learnBtn.BackgroundColor3 = if ok then Color3.fromRGB(60, 140, 80) else Color3.fromRGB(60, 62, 72)
			learnBtn.Text = string.format("LEARN  (%d credit%s)", n.cost, if n.cost == 1 then "" else "s")
		end
	end
end
for _, attr in { "SkillList", "Credits", "CreditsBought", "Gold" } do
	player:GetAttributeChangedSignal(attr):Connect(refresh)
end

local function act(action: string, id: string?)
	local ok, msg = SkillAction:InvokeServer(action, id)
	resultLabel.TextColor3 = if ok then Color3.fromRGB(150, 230, 150) else Color3.fromRGB(255, 150, 150)
	resultLabel.Text = tostring(msg or "")
	refresh()
end
learnBtn.MouseButton1Click:Connect(function()
	if selected and learnBtn.Active then
		act("learn", selected)
	end
end)
buyBtn.MouseButton1Click:Connect(function()
	act("buyCredit")
end)
local respecArmed = 0
respecBtn.MouseButton1Click:Connect(function()
	if os.clock() - respecArmed > 3 then
		respecArmed = os.clock()
		resultLabel.TextColor3 = Color3.fromRGB(255, 210, 120)
		resultLabel.Text = "Click again to confirm changing course"
		return
	end
	respecArmed = 0
	act("respec")
end)

local function setOpen(open: boolean)
	overlay.Visible = open
	if open then
		refresh()
	end
end
openBtn.MouseButton1Click:Connect(function()
	setOpen(not overlay.Visible)
end)
-- the Degree Planner kiosk in Queen's Building opens the same UI
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	if game:GetService("CollectionService"):HasTag(prompt, "PlannerKiosk") then
		setOpen(true)
	end
end)
closeBtn.MouseButton1Click:Connect(function()
	setOpen(false)
end)

-- Ultimate button ---------------------------------------------------------------
local ultBtn = Instance.new("TextButton")
ultBtn.Name = "Ultimate"
ultBtn.AnchorPoint = Vector2.new(1, 1)
ultBtn.Position = UDim2.new(1, -24, 1, -220)
ultBtn.Size = UDim2.fromOffset(96, 96)
ultBtn.BackgroundColor3 = PANEL
ultBtn.Text = ""
ultBtn.Visible = false
ultBtn.Parent = gui
corner(ultBtn, 100)
local ultStroke = stroke(ultBtn, WHITE, 4)
local ultName = text(ultBtn, { Position = UDim2.fromScale(0.1, 0.2), Size = UDim2.fromScale(0.8, 0.36), TextScaled = true, Text = "" })
local ultKey = text(ultBtn, { Position = UDim2.fromScale(0.25, 0.58), Size = UDim2.fromScale(0.5, 0.24), TextScaled = true, TextColor3 = Color3.fromRGB(240, 200, 80), Text = "Q" })

local function fireUlt()
	if player:GetAttribute("Ultimate") then
		UseUltimate:FireServer()
	end
end
ultBtn.MouseButton1Click:Connect(fireUlt)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.K then
		setOpen(not overlay.Visible)
	elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonY then
		fireUlt()
	end
end)

RunService.Heartbeat:Connect(function(dt)
	local ult = player:GetAttribute("Ultimate")
	ultBtn.Visible = ult ~= nil
	if ult then
		local cfg = Skills.Ultimates[ult]
		local now = workspace:GetServerTimeNow()
		local activeLeft = (player:GetAttribute("UltActiveUntil") or 0) - now
		local cdLeft = (player:GetAttribute("UltReadyAt") or 0) - now
		ultStroke.Color = cfg.color
		if activeLeft > 0 then
			pulse += dt * 6
			ultBtn.BackgroundColor3 = cfg.color:Lerp(WHITE, 0.25 + 0.15 * math.sin(pulse))
			ultName.Text = string.format("ACTIVE %ds", math.ceil(activeLeft))
			ultName.TextColor3 = BG
		elseif cdLeft > 0 then
			ultBtn.BackgroundColor3 = Color3.fromRGB(38, 40, 52)
			ultName.Text = string.format("%ds", math.ceil(cdLeft))
			ultName.TextColor3 = DIM
		else
			ultBtn.BackgroundColor3 = PANEL
			ultName.Text = string.upper(cfg.name)
			ultName.TextColor3 = cfg.color
		end
		ultKey.Text = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "TAP" else "Q"
	end
end)

refresh()
