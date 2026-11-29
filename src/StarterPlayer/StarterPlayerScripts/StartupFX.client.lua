-- AI Startup Quarter client: maximum-dopamine purchase FX, buzzword ticker, live valuation leaderboard,
-- hype streak meter, affordability colours on your buy pads, rainbow billboards.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local TY = require(Config:WaitForChild("Tycoon"))
local Startups = require(Config:WaitForChild("Startups"))
local fxRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("StartupFX")
local camera = workspace.CurrentCamera
local rng = Random.new()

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

local gui = Instance.new("ScreenGui")
gui.Name = "StartupFX"
gui.ResetOnSpawn = false
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(o, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 8)
	c.Parent = o
end
local function label(parent, props)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.2
	for k, v in props do
		(t :: any)[k] = v
	end
	t.Parent = parent
	return t
end

-- Camera shake + confetti ------------------------------------------------------
local shakeUntil, shakeAmp = 0, 0
RunService:BindToRenderStep("StartupShake", Enum.RenderPriority.Camera.Value + 1, function()
	local now = os.clock()
	if now < shakeUntil then
		local a = shakeAmp * (shakeUntil - now)
		camera.CFrame *= CFrame.Angles(rng:NextNumber(-a, a) * 0.02, rng:NextNumber(-a, a) * 0.02, 0) + Vector3.new(rng:NextNumber(-a, a), rng:NextNumber(-a, a), 0) * 0.15
	end
end)
local function shake(amp: number, dur: number)
	shakeAmp = amp / dur
	shakeUntil = os.clock() + dur
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 120)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 60)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 255, 140)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 200, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 90, 255)),
})
local function confetti(position: Vector3?, amount: number)
	local pos = position or (camera.CFrame * CFrame.new(0, 2, -10)).Position
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.Position = pos + Vector3.new(0, 2, 0)
	p.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Color = RAINBOW
	e.Size = NumberSequence.new(0.35, 0.15)
	e.Lifetime = NumberRange.new(1.2, 2.2)
	e.Speed = NumberRange.new(25, 45)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -40, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-400, 400)
	e.LightEmission = 0.6
	e.Enabled = false
	e.Parent = p
	e:Emit(amount)
	task.delay(3, function()
		p:Destroy()
	end)
end

-- Big popups ----------------------------------------------------------------
local popupToken = 0
local popup = label(gui, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	Size = UDim2.new(0.8, 0, 0, 70),
	TextScaled = true,
	TextTransparency = 1,
	TextStrokeTransparency = 1,
	Text = "",
})
local sub = label(gui, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	Size = UDim2.new(0.6, 0, 0, 34),
	TextScaled = true,
	TextTransparency = 1,
	TextStrokeTransparency = 1,
	Text = "",
})
sub.Position = UDim2.new(0.5, 0, 0.42, 58)
local pmax = Instance.new("UITextSizeConstraint")
pmax.MaxTextSize = 64
pmax.Parent = popup
local rainbowT = 0
local function showPopup(main: string, subtitle: string, hold: number)
	popupToken += 1
	local token = popupToken
	popup.Text = main
	sub.Text = subtitle
	for _, l in { popup, sub } do
		l.TextTransparency = 0
		l.TextStrokeTransparency = 0.1
	end
	popup.Rotation = rng:NextNumber(-6, 6)
	popup.Size = UDim2.new(1.1, 0, 0, 110)
	TweenService:Create(popup, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.new(0.8, 0, 0, 70) }):Play()
	task.delay(hold, function()
		if token == popupToken then
			for _, l in { popup, sub } do
				TweenService:Create(l, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
		end
	end)
end

local function flyText(text: string, color: Color3)
	local t = label(gui, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, rng:NextInteger(-120, 120), 0.7, 0),
		Size = UDim2.fromOffset(300, 46),
		TextScaled = true,
		TextColor3 = color,
		Text = text,
	})
	TweenService:Create(t, TweenInfo.new(1.2, Enum.EasingStyle.Quad), { Position = t.Position - UDim2.fromOffset(0, 160), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.3, function()
		t:Destroy()
	end)
end

local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.new(1, 1, 1)
flash.BackgroundTransparency = 1
flash.ZIndex = 0
flash.Parent = gui

-- sound effects (free Creator Store audio in SoundService.StartupSounds)
local soundFolder = game:GetService("SoundService"):WaitForChild("StartupSounds", 10)
local function play(name: string, pitch: number?)
	local s = soundFolder and soundFolder:FindFirstChild(name) :: Sound?
	if s then
		local c = s:Clone()
		c.PlaybackSpeed = pitch or 1
		c.Parent = gui
		c:Play()
		c.Ended:Once(function()
			c:Destroy()
		end)
	end
end

fxRemote.OnClientEvent:Connect(function(kind: string, info)
	info = info or {}
	if kind == "purchase" then
		play("Purchase", 1 + math.min(info.streak or 0, 10) * 0.04) -- pitch climbs with the hype streak
	elseif kind == "collect" then
		play("Collect")
	else
		play("LevelUp")
		play("Purchase", 0.8)
	end
	if kind == "purchase" then
		confetti(info.position, 70)
		shake(0.8, 0.3)
		showPopup("SHIPPED: " .. string.upper(info.name or ""), (info.effect or "") .. "   " .. (info.buzz or ""), 2)
		flyText("+" .. money(info.cost or 0) .. " VALUATION", Color3.fromRGB(255, 220, 80))
		if (info.streak or 0) >= 2 then
			flyText(string.format("HYPE STREAK x%d!", info.streak), Color3.fromRGB(255, 80, 200))
		end
	elseif kind == "floor" then
		confetti(info.position, 160)
		confetti(nil, 80)
		shake(1.6, 0.6)
		showPopup("NEW FLOOR: " .. string.upper(info.level or ""), "SCALE! SCALE! SCALE!", 2.6)
	elseif kind == "ipo" then
		flash.BackgroundTransparency = 0
		TweenService:Create(flash, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
		for i = 1, 6 do
			task.delay(i * 0.25, confetti, nil, 120)
		end
		shake(3, 1.2)
		showPopup("IPO!!! DING DING DING", "YOU ARE NOW A PUBLIC COMPANY. NO REGRETS.", 4)
	elseif kind == "collect" then
		flyText("+" .. money(info.amount or 0), Color3.fromRGB(255, 220, 80))
		shake(0.3, 0.15)
	elseif kind == "vc" then
		confetti(info.position, 120)
		shake(1.2, 0.4)
		showPopup("TERM SHEET SIGNED!", "+" .. money(info.amount or 0) .. " OF VIBES-BASED FUNDING", 2.2)
	elseif kind == "claim" then
		confetti(nil, 120)
		showPopup("WELCOME TO " .. string.upper(info.company or ""), "YOU ARE NOW A FOUNDER. HOODIE ISSUED.", 3)
	elseif kind == "raise" then
		confetti(nil, 160)
		shake(2, 0.8)
		showPopup("RAISED: " .. string.upper(info.round or ""), "PERMANENT INCOME BOOST. DO IT ALL AGAIN, BUT BIGGER.", 3)
	end
end)

-- Buzzword ticker (only once you own a startup) -----------------------------------------
-- sits up in Roblox's top bar (its own ScreenGui ignores the inset), small and dim
local tickerGui = Instance.new("ScreenGui")
tickerGui.Name = "StartupTicker"
tickerGui.ResetOnSpawn = false
tickerGui.IgnoreGuiInset = true
tickerGui.DisplayOrder = 3
tickerGui.Parent = player:WaitForChild("PlayerGui")
local ticker = Instance.new("Frame")
ticker.AnchorPoint = Vector2.new(0.5, 0)
ticker.Position = UDim2.new(0.5, 0, 0, 12)
ticker.Size = UDim2.fromOffset(340, 16)
ticker.BackgroundColor3 = Color3.fromRGB(15, 15, 22)
ticker.BackgroundTransparency = 0.6
ticker.ClipsDescendants = true
ticker.Visible = false
ticker.Parent = tickerGui
corner(ticker, 8)
local tickerText = label(ticker, {
	Size = UDim2.new(4, 0, 1, 0),
	TextSize = 12,
	Font = Enum.Font.GothamMedium,
	TextTransparency = 0.25,
	TextStrokeTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
})
local words = table.clone(Startups.Buzzwords)
for _, w in { "MCP", "RAG", "LLM", "AGENTS", "GPUs", "CLAWD", "CHADGPT", "GEMMY", "LLAMARAMA", "SERVERS", "TOKENS", "EMBEDDINGS", "VECTOR DB", "FINE-TUNING" } do
	table.insert(words, w)
end
local tickerX = 0

-- Leaderboard -----------------------------------------------------------------
local board = Instance.new("Frame")
board.AnchorPoint = Vector2.new(1, 0)
board.Position = UDim2.new(1, -12, 0, 200)
board.Size = UDim2.fromOffset(250, 236)
board.BackgroundColor3 = Color3.fromRGB(15, 15, 22)
board.BackgroundTransparency = 0.15
board.Parent = gui
corner(board, 10)
local bstroke = Instance.new("UIStroke")
bstroke.Thickness = 2
bstroke.Parent = board
local btitle = label(board, { Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 0, 24), TextScaled = true, Text = "AI RACE - VALUATION" })
local rows = {}
for i = 1, 8 do
	local r = Instance.new("Frame")
	r.Position = UDim2.fromOffset(8, 30 + (i - 1) * 25)
	r.Size = UDim2.new(1, -16, 0, 23)
	r.BackgroundColor3 = Color3.fromRGB(35, 35, 48)
	r.BackgroundTransparency = 0.3
	r.Parent = board
	corner(r, 6)
	local name = label(r, { Position = UDim2.fromOffset(6, 0), Size = UDim2.new(0.62, -6, 1, 0), TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBold })
	local val = label(r, { Position = UDim2.new(0.62, 0, 0, 0), Size = UDim2.new(0.38, -6, 1, 0), TextScaled = true, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(255, 220, 80) })
	rows[i] = { frame = r, name = name, val = val }
end

local hype = label(gui, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 442),
	Size = UDim2.fromOffset(250, 34),
	TextScaled = true,
	TextColor3 = Color3.fromRGB(255, 80, 200),
	Text = "",
})

local function myPlotModel(): Model?
	local idx = player:GetAttribute("StartupPlot")
	if not idx then
		return nil
	end
	local quarter = workspace:FindFirstChild("StartupQuarter")
	local plotsF = quarter and quarter:FindFirstChild("Plots")
	if not plotsF then
		return nil
	end
	for _, m in plotsF:GetChildren() do
		if m:GetAttribute("Index") == idx then
			return m
		end
	end
	return nil
end

local lastBoard = 0
RunService.Heartbeat:Connect(function(dt)
	rainbowT += dt
	local hue = (rainbowT * 0.6) % 1
	popup.TextColor3 = Color3.fromHSV(hue, 0.8, 1)
	sub.TextColor3 = Color3.fromHSV((hue + 0.5) % 1, 0.6, 1)
	bstroke.Color = Color3.fromHSV(hue, 0.9, 1)
	btitle.TextColor3 = Color3.fromHSV((hue + 0.3) % 1, 0.7, 1)

	local mine = myPlotModel()
	ticker.Visible = mine ~= nil
	if mine then
		tickerX -= dt * 45
		if tickerX < -1600 then
			tickerX = 0
		end
		if tickerText.Text == "" or tickerX == 0 then
			local pick = {}
			for i = 1, 18 do
				table.insert(pick, words[rng:NextInteger(1, #words)])
			end
			tickerText.Text = "   " .. table.concat(pick, "   //   ")
		end
		tickerText.Position = UDim2.fromOffset(tickerX + ticker.AbsoluteSize.X, 0)
		tickerText.TextColor3 = Color3.fromRGB(190, 200, 220)
	end

	-- hype streak meter
	local left = (player:GetAttribute("HypeUntil") or 0) - workspace:GetServerTimeNow()
	local streak = player:GetAttribute("HypeStreak") or 0
	if left > 0 and streak > 0 then
		hype.Text = string.format("HYPE x%.1f  (%ds)", 1 + 0.1 * streak, math.ceil(left))
		hype.TextColor3 = Color3.fromHSV(hue, 0.8, 1)
		hype.Rotation = math.sin(rainbowT * 12) * 3
	else
		hype.Text = ""
	end

	-- rainbow billboards everywhere
	local now = os.clock()
	if now - lastBoard < 0.5 then
		return
	end
	lastBoard = now
	local quarter = workspace:FindFirstChild("StartupQuarter")
	local plotsF = quarter and quarter:FindFirstChild("Plots")
	if not plotsF then
		return
	end
	local list = {}
	for _, m in plotsF:GetChildren() do
		if m:GetAttribute("Company") then
			table.insert(list, m)
		end
	end
	table.sort(list, function(a, b)
		return (a:GetAttribute("Valuation") or 0) > (b:GetAttribute("Valuation") or 0)
	end)
	for i, row in rows do
		local m = list[i]
		row.frame.Visible = m ~= nil
		if m then
			local ownerName = m:GetAttribute("OwnerName") or ""
			local crown = if i == 1 and (m:GetAttribute("Valuation") or 0) > 0 then "[#1] " else string.format("%d. ", i)
			row.name.Text = crown .. m:GetAttribute("Company") .. (if ownerName ~= "" then " (" .. ownerName .. ")" else " (open)")
			row.name.TextColor3 = m:GetAttribute("Accent") or Color3.new(1, 1, 1)
			row.val.Text = money(m:GetAttribute("Valuation") or 0)
			row.frame.BackgroundColor3 = if m == mine then Color3.fromRGB(70, 50, 110) elseif i == 1 then Color3.fromRGB(90, 70, 20) else Color3.fromRGB(35, 35, 48)
		end
	end
	-- your buy pads: green if affordable, red if not
	if mine then
		local gold = player:GetAttribute("Gold") or 0
		local tower = mine:FindFirstChild("Tower")
		local pads = tower and tower:FindFirstChild("Pads")
		if pads then
			for _, pad in pads:GetChildren() do
				local b = TY.ById[pad.Name]
				if b and pad:IsA("BasePart") and pad.Transparency < 1 then
					pad.Color = if gold >= b.cost then Color3.fromRGB(60, 255, 120) else Color3.fromRGB(255, 60, 80)
				end
			end
		end
	end
	for _, m in plotsF:GetChildren() do
		local tower = m:FindFirstChild("Tower")
		local items = tower and tower:FindFirstChild("Items")
		if items then
			for _, d in items:GetDescendants() do
				if d:IsA("BasePart") and d:GetAttribute("Rainbow") and d.Transparency < 1 then
					d.Color = Color3.fromHSV(hue, 0.85, 1)
				end
			end
		end
	end
end)
