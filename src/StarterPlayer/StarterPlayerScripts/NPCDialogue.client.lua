-- Talk to the students in Queen's Building: a speech bubble cycles through their lines.
-- Pressing Talk again skips to the next line. Entirely client-side.
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local NPCs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("NPCs"))

local LINE_TIME = 4

type Convo = { gui: BillboardGui, label: TextLabel, index: number, token: number }
local convos: { [Instance]: Convo } = {}

local function bubble(head: BasePart): (BillboardGui, TextLabel)
	local bb = Instance.new("BillboardGui")
	bb.Name = "SpeechBubble"
	bb.Size = UDim2.fromOffset(280, 90)
	bb.StudsOffset = Vector3.new(0, 3.4, 0)
	bb.MaxDistance = 60
	bb.Adornee = head
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(250, 250, 250)
	frame.Parent = bb
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = frame
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = frame
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamMedium
	t.TextColor3 = Color3.fromRGB(25, 28, 38)
	t.TextScaled = true
	t.TextWrapped = true
	t.Parent = frame
	local sc = Instance.new("UITextSizeConstraint")
	sc.MaxTextSize = 18
	sc.Parent = t
	bb.Parent = head
	return bb, t
end

local function show(prompt: ProximityPrompt)
	local cfg = NPCs.ById[prompt:GetAttribute("NPC")]
	local head = prompt.Parent
	if not cfg or not head or not head:IsA("BasePart") then
		return
	end
	local convo = convos[head]
	if convo and convo.gui.Parent then
		convo.index += 1
	else
		local gui, label = bubble(head)
		convo = { gui = gui, label = label, index = 1, token = 0 }
		convos[head] = convo
	end
	local c = convo :: Convo
	if c.index > #cfg.lines then
		c.gui:Destroy()
		convos[head] = nil
		return
	end
	c.label.Text = string.format("%s: %s", cfg.name, cfg.lines[c.index])
	c.gui.StudsOffset = Vector3.new(0, 3.1, 0)
	TweenService:Create(c.gui, TweenInfo.new(0.2, Enum.EasingStyle.Back), { StudsOffset = Vector3.new(0, 3.4, 0) }):Play()
	c.token += 1
	local token = c.token
	-- auto-advance through the remaining lines, then close
	task.delay(LINE_TIME, function()
		if convos[head] == c and c.token == token then
			show(prompt)
		end
	end)
end

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if CollectionService:HasTag(prompt, "NPCTalk") then
		show(prompt)
	end
end)
