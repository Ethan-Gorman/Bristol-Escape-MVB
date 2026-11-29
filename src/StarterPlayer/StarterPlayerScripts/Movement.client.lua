-- Parkour movement: jog (default), sprint (Shift, stamina), army crawl (C), slide tackle (C while sprinting),
-- double jump with a front flip (Space in the air), wall jump (Space by a wall in the air), wall slide.
-- Movement is client-driven (the client owns its character's physics). Poses are drawn by overriding
-- joint Transforms after the Animator runs, and shared with other players via the "Pose" attribute.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local moveStateRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("MoveState")

-- Tuning ------------------------------------------------------------------
local SPRINT_MULT = 1.6
local CRAWL_MULT = 0.3
local STAMINA_MAX = 100
local SPRINT_DRAIN = 22 -- per second
local STAMINA_REGEN = 30 -- per second
local REGEN_DELAY = 0.8
local EXHAUSTED_UNTIL = 25 -- after running dry, sprint unlocks again at this much stamina
local DOUBLE_JUMP_COST = 20
local DOUBLE_JUMP_VY = 50
local FLIP_TIME = 0.5
local WALL_JUMP_UP = 50
local WALL_JUMP_OUT = 38
local WALL_JUMP_MAX = 4 -- per airtime
local WALL_REACH = 2.6
local WALL_SLIDE_VY = -9
local SLIDE_TIME = 0.8
local SLIDE_BOOST = 1.5
local LOW_HIP = 0.4 -- hip height while crawling / sliding
local BASE_FOV, SPRINT_FOV = 70, 82

-- Poses ------------------------------------------------------------------
-- Each pose returns joint-name -> Transform. Joints not listed keep their normal animation.
local A, r = CFrame.Angles, math.rad
local JOINT_PARTS = {
	Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head",
	RightShoulder = "RightUpperArm", RightElbow = "RightLowerArm",
	LeftShoulder = "LeftUpperArm", LeftElbow = "LeftLowerArm",
	RightHip = "RightUpperLeg", RightKnee = "RightLowerLeg",
	LeftHip = "LeftUpperLeg", LeftKnee = "LeftLowerLeg",
}

local POSES = {}

-- army crawl: flat on the front, head up, elbows and knees working alternately
function POSES.crawl(t: number, moving: boolean)
	local s = if moving then math.sin(t * 7) else 0
	return {
		Root = CFrame.new(0, 0.3, 0) * A(r(-88), 0, 0), -- lifted so the body rests on the floor, not in it
		Waist = A(0, r(6 * s), 0),
		Neck = A(r(55), 0, 0),
		RightShoulder = A(r(150 + 22 * s), 0, r(-12)),
		LeftShoulder = A(r(150 - 22 * s), 0, r(12)),
		RightElbow = A(r(-45 - 25 * s), 0, 0),
		LeftElbow = A(r(-45 + 25 * s), 0, 0),
		RightHip = A(r(-8 - 14 * s), 0, r(8)),
		LeftHip = A(r(-8 + 14 * s), 0, r(-8)),
		RightKnee = A(r(-20 - 25 * math.max(s, 0)), 0, 0),
		LeftKnee = A(r(-20 - 25 * math.max(-s, 0)), 0, 0),
	}
end

-- football slide tackle: leaning back, lead leg out straight, trailing leg tucked, one hand down
function POSES.slide(_t: number, _moving: boolean)
	return {
		Root = CFrame.new(0, -0.55, 0) * A(r(62), 0, 0),
		Waist = A(r(-18), 0, 0),
		Neck = A(r(-40), 0, 0),
		RightHip = A(r(28), 0, 0),
		RightKnee = CFrame.identity,
		LeftHip = A(r(70), 0, r(-8)),
		LeftKnee = A(r(-100), 0, 0),
		RightShoulder = A(r(-35), 0, r(25)),
		RightElbow = A(r(10), 0, 0),
		LeftShoulder = A(r(70), 0, r(-55)),
		LeftElbow = A(r(35), 0, 0),
	}
end

-- double-jump front flip with a tuck
function POSES.flip(t: number, _moving: boolean)
	local f = math.clamp(t / FLIP_TIME, 0, 1)
	local ease = f * f * (3 - 2 * f)
	local tuck = math.sin(f * math.pi)
	return {
		Root = A(r(-360 * ease), 0, 0),
		RightHip = A(r(95 * tuck), 0, 0),
		LeftHip = A(r(95 * tuck), 0, 0),
		RightKnee = A(r(-110 * tuck), 0, 0),
		LeftKnee = A(r(-110 * tuck), 0, 0),
		RightShoulder = A(r(40 * tuck), 0, r(15 * tuck)),
		LeftShoulder = A(r(40 * tuck), 0, r(-15 * tuck)),
		Neck = A(r(-25 * tuck), 0, 0),
	}
end

type Active = { pose: string, start: number, joints: { [string]: Instance } }
local active: { [Model]: Active } = {}

local function findJoints(model: Model): { [string]: Instance }
	local joints = {}
	for name, partName in JOINT_PARTS do
		local part = model:FindFirstChild(partName)
		local j = part and part:FindFirstChild(name)
		if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then
			joints[name] = j
		end
	end
	return joints
end

local function showPose(model: Model, pose: string)
	if pose == "none" or not POSES[pose] then
		active[model] = nil -- the Animator takes the joints back next frame
	elseif not active[model] or active[model].pose ~= pose then
		active[model] = { pose = pose, start = os.clock(), joints = findJoints(model) }
	end
end

-- after animations are applied, before physics/render: override posed joints
RunService.Stepped:Connect(function()
	local now = os.clock()
	for model, info in active do
		if not model.Parent then
			active[model] = nil
			continue
		end
		local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local v = if hrp then hrp.AssemblyLinearVelocity else Vector3.zero
		local moving = Vector3.new(v.X, 0, v.Z).Magnitude > 1
		for name, cf in POSES[info.pose](now - info.start, moving) do
			local j: any = info.joints[name]
			if j then
				j.Transform = cf
			end
		end
	end
end)

-- other players' poses come through their character's "Pose" attribute
local function watchOther(other: Player)
	if other == player then
		return
	end
	local function hook(c: Model)
		local function update()
			showPose(c, c:GetAttribute("Pose") or "none")
		end
		c:GetAttributeChangedSignal("Pose"):Connect(update)
		update()
	end
	other.CharacterAdded:Connect(hook)
	if other.Character then
		hook(other.Character)
	end
end
for _, p in Players:GetPlayers() do
	watchOther(p)
end
Players.PlayerAdded:Connect(watchOther)

-- Local state --------------------------------------------------------------
local char: Model?, hum: Humanoid?, root: BasePart?
local baseHip = 2
local sprintHeld = false
local crawling = false
local sliding = false
local flipping = false
local lowered = false
local stamina = STAMINA_MAX
local exhausted = false
local lastDrain = 0
local airJumpUsed = false
local wallJumps = 0
local lastGrounded = 0
local lastJumpRequest = 0
local lastAirJump = 0
local sentPose = "none"

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

-- Cardio (skill tree) raises max stamina and regen via the StaminaMult attribute
local function staminaMult(): number
	return player:GetAttribute("StaminaMult") or 1
end

local function grounded(): boolean
	return hum ~= nil and hum.FloorMaterial ~= Enum.Material.Air
end

local function findWall(): RaycastResult?
	if not root or not hum or not char then
		return nil
	end
	rayParams.FilterDescendantsInstances = { char }
	local dirs = { root.CFrame.LookVector, root.CFrame.RightVector, -root.CFrame.RightVector, -root.CFrame.LookVector }
	if hum.MoveDirection.Magnitude > 0.1 then
		table.insert(dirs, 1, hum.MoveDirection.Unit)
	end
	for _, d in dirs do
		local flat = Vector3.new(d.X, 0, d.Z)
		if flat.Magnitude > 0.01 then
			local hit = workspace:Raycast(root.Position, flat.Unit * WALL_REACH, rayParams)
			if hit and math.abs(hit.Normal.Y) < 0.35 then
				return hit
			end
		end
	end
	return nil
end

local function canStand(): boolean
	if not root or not char then
		return true
	end
	rayParams.FilterDescendantsInstances = { char }
	local need = (baseHip + 3.4) - (LOW_HIP + 1)
	return workspace:Spherecast(root.Position, 0.9, Vector3.new(0, need, 0), rayParams) == nil
end

local function wallPuff(position: Vector3)
	local ring = Instance.new("Part")
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(120, 200, 255)
	ring.Transparency = 0.3
	ring.Size = Vector3.new(0.2, 2, 2)
	ring.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace
	TweenService:Create(ring, TweenInfo.new(0.35), { Size = Vector3.new(0.2, 7, 7), Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.4)
end

-- only the HumanoidRootPart collides while low or flipping, so posed limbs never snag
local function setBodyCollision(off: boolean)
	if not char then
		return
	end
	for _, part in char:GetDescendants() do
		if part:IsA("BasePart") and part ~= root then
			part.CollisionGroup = if off then "Crawling" else "Default"
		end
	end
end

local function refreshPose()
	if not char then
		return
	end
	local pose = if sliding then "slide" elseif crawling then "crawl" elseif flipping then "flip" else "none"
	showPose(char, pose)
	setBodyCollision(pose ~= "none")
	if pose ~= sentPose then
		sentPose = pose
		moveStateRemote:FireServer(pose)
	end
end

local function setLow(on: boolean)
	if not hum or lowered == on then
		return
	end
	lowered = on
	hum.HipHeight = if on then LOW_HIP else baseHip
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, not on)
end

local function setCrawl(on: boolean)
	if not hum or on == crawling then
		return
	end
	if not on and not canStand() then
		return -- something overhead; stay down
	end
	crawling = on
	flipping = false
	setLow(on or sliding)
	refreshPose()
end

local function startSlide()
	if not hum or not root or sliding then
		return
	end
	sliding = true
	setLow(true)
	refreshPose()
	local look = root.CFrame.LookVector
	local dir = Vector3.new(look.X, 0, look.Z).Unit
	local speed = (player:GetAttribute("BaseWalkSpeed") or 16) * SPRINT_MULT * SLIDE_BOOST
	local t0 = os.clock()
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local t = os.clock() - t0
		if not root or not hum or hum.Health <= 0 or t >= SLIDE_TIME then
			conn:Disconnect()
			sliding = false
			if canStand() then
				setLow(crawling)
			else
				crawling = true -- slid under something: stay down
			end
			refreshPose()
			return
		end
		local v = root.AssemblyLinearVelocity
		local s = speed * (1 - 0.6 * t / SLIDE_TIME)
		root.AssemblyLinearVelocity = Vector3.new(dir.X * s, v.Y, dir.Z * s)
	end)
end

local function startFlip()
	flipping = true
	refreshPose()
	local myChar = char
	task.delay(FLIP_TIME, function()
		if char == myChar and flipping then
			flipping = false
			refreshPose()
		end
	end)
end

-- Input ---------------------------------------------------------------------
local function onSprint(_, inputState)
	if inputState == Enum.UserInputState.Begin then
		sprintHeld = true
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		sprintHeld = false
	end
	return Enum.ContextActionResult.Sink
end

local function onCrawl(_, inputState)
	if inputState ~= Enum.UserInputState.Begin or not hum then
		return Enum.ContextActionResult.Sink
	end
	local moving = hum.MoveDirection.Magnitude > 0.1
	if sprintHeld and moving and grounded() and not crawling and not exhausted then
		startSlide()
	elseif not sliding then
		setCrawl(not crawling)
	end
	return Enum.ContextActionResult.Sink
end

ContextActionService:BindAction("MVB_Sprint", onSprint, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
ContextActionService:SetTitle("MVB_Sprint", "Sprint")
ContextActionService:SetPosition("MVB_Sprint", UDim2.new(1, -170, 1, -150))
ContextActionService:BindAction("MVB_Crawl", onCrawl, true, Enum.KeyCode.C, Enum.KeyCode.ButtonB)
ContextActionService:SetTitle("MVB_Crawl", "Crawl")
ContextActionService:SetPosition("MVB_Crawl", UDim2.new(1, -230, 1, -95))

-- Double jump / wall jump: JumpRequest repeats while held, so treat a burst as one press.
UserInputService.JumpRequest:Connect(function()
	local now = os.clock()
	local isNewPress = now - lastJumpRequest > 0.2
	lastJumpRequest = now
	if not isNewPress or not hum or not root or hum.Health <= 0 or crawling or sliding then
		return
	end
	if grounded() or now - lastGrounded < 0.12 or now - lastAirJump < 0.2 then
		return -- normal ground jump is handled by the Humanoid
	end
	local wall = findWall()
	if wall and wallJumps < WALL_JUMP_MAX then
		wallJumps += 1
		lastAirJump = now
		airJumpUsed = false -- kicking off a wall refreshes the double jump
		local n = Vector3.new(wall.Normal.X, 0, wall.Normal.Z).Unit
		root.CFrame = CFrame.lookAt(root.Position, root.Position + n)
		root.AssemblyLinearVelocity = n * WALL_JUMP_OUT + Vector3.new(0, WALL_JUMP_UP, 0)
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
		wallPuff(wall.Position)
	elseif not airJumpUsed and stamina >= DOUBLE_JUMP_COST then
		airJumpUsed = true
		lastAirJump = now
		stamina -= DOUBLE_JUMP_COST
		lastDrain = now
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X, DOUBLE_JUMP_VY, v.Z)
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
		startFlip()
	end
end)

-- Stamina meter (top-left, under the gold/stats panel) ---------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "MovementHUD"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Stamina"
panel.Position = UDim2.fromOffset(12, 110)
panel.Size = UDim2.fromOffset(230, 46)
panel.BackgroundColor3 = Color3.fromRGB(20, 24, 36)
panel.BackgroundTransparency = 0.2
panel.Parent = gui
local pc = Instance.new("UICorner")
pc.CornerRadius = UDim.new(0, 10)
pc.Parent = panel
local pp = Instance.new("UIPadding")
pp.PaddingLeft = UDim.new(0, 12)
pp.PaddingRight = UDim.new(0, 12)
pp.PaddingTop = UDim.new(0, 6)
pp.Parent = panel

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Size = UDim2.new(0.5, 0, 0, 16)
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.TextColor3 = Color3.fromRGB(180, 230, 255)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "STAMINA"
title.Parent = panel
local modeLabel = Instance.new("TextLabel")
modeLabel.BackgroundTransparency = 1
modeLabel.Position = UDim2.fromScale(0.5, 0)
modeLabel.Size = UDim2.new(0.5, 0, 0, 16)
modeLabel.Font = Enum.Font.GothamBold
modeLabel.TextSize = 13
modeLabel.TextColor3 = Color3.new(1, 1, 1)
modeLabel.TextXAlignment = Enum.TextXAlignment.Right
modeLabel.Text = "JOG  100%"
modeLabel.Parent = panel
local barBack = Instance.new("Frame")
barBack.Position = UDim2.fromOffset(0, 20)
barBack.Size = UDim2.new(1, 0, 0, 12)
barBack.BackgroundColor3 = Color3.fromRGB(45, 50, 65)
barBack.Parent = panel
local bc = Instance.new("UICorner")
bc.CornerRadius = UDim.new(1, 0)
bc.Parent = barBack
local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(1, 1)
barFill.BackgroundColor3 = Color3.fromRGB(90, 210, 255)
barFill.Parent = barBack
local fc = Instance.new("UICorner")
fc.CornerRadius = UDim.new(1, 0)
fc.Parent = barFill
-- tick showing the double-jump cost
local tick = Instance.new("Frame")
tick.Position = UDim2.new(DOUBLE_JUMP_COST / STAMINA_MAX, -1, 0, 0)
tick.Size = UDim2.new(0, 2, 1, 0)
tick.BackgroundColor3 = Color3.fromRGB(20, 24, 36)
tick.BorderSizePixel = 0
tick.ZIndex = 2
tick.Parent = barBack

local hint = Instance.new("TextLabel")
hint.Position = UDim2.fromOffset(12, 162)
hint.Size = UDim2.fromOffset(230, 64)
hint.BackgroundColor3 = Color3.fromRGB(20, 24, 36)
hint.BackgroundTransparency = 0.35
hint.Font = Enum.Font.Gotham
hint.TextSize = 12
hint.TextColor3 = Color3.fromRGB(200, 210, 225)
hint.TextXAlignment = Enum.TextXAlignment.Left
hint.TextYAlignment = Enum.TextYAlignment.Top
hint.Text = "Shift: sprint    C: crawl\nSprint + C: slide tackle\nSpace in air: flip (double jump)\nSpace by a wall in air: wall jump"
hint.Parent = gui
local hp = Instance.new("UIPadding")
hp.PaddingLeft = UDim.new(0, 8)
hp.PaddingTop = UDim.new(0, 6)
hp.Parent = hint
local hc = Instance.new("UICorner")
hc.CornerRadius = UDim.new(0, 8)
hc.Parent = hint
if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
	hint.Text = "Sprint / Crawl buttons\nSprint + Crawl: slide tackle\nJump in air: flip (double jump)\nJump by a wall in air: wall jump"
end
task.delay(20, function()
	TweenService:Create(hint, TweenInfo.new(1), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
end)

-- Character lifecycle ------------------------------------------------------
local function onCharacter(c: Model)
	char = c
	hum = c:WaitForChild("Humanoid") :: Humanoid
	root = c:WaitForChild("HumanoidRootPart") :: BasePart
	c:WaitForChild("LowerTorso", 5)
	task.wait() -- let auto-scaling settle HipHeight
	baseHip = (hum :: Humanoid).HipHeight
	crawling, sliding, flipping, lowered = false, false, false, false
	stamina = STAMINA_MAX * staminaMult()
	exhausted = false
	airJumpUsed = false
	wallJumps = 0
	sentPose = ""
	refreshPose()
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

-- Per-frame update ------------------------------------------------------------
local camera = workspace.CurrentCamera
RunService.Heartbeat:Connect(function(dt)
	if not hum or not root or hum.Health <= 0 or not hum.Parent then
		return
	end
	local now = os.clock()
	local onGround = grounded()
	if onGround then
		airJumpUsed = false
		wallJumps = 0
		lastGrounded = now
	end

	local moving = hum.MoveDirection.Magnitude > 0.1
	local sprinting = sprintHeld and moving and not crawling and not sliding and not exhausted
	if sprinting then
		stamina -= SPRINT_DRAIN * dt
		lastDrain = now
		if stamina <= 0 then
			stamina = 0
			exhausted = true
		end
	elseif now - lastDrain > REGEN_DELAY then
		stamina = math.min(STAMINA_MAX * staminaMult(), stamina + STAMINA_REGEN * staminaMult() * dt)
	end
	if exhausted and stamina >= EXHAUSTED_UNTIL then
		exhausted = false
	end

	local base = player:GetAttribute("BaseWalkSpeed") or 16
	if not sliding then
		local mult = if crawling then CRAWL_MULT elseif sprinting then SPRINT_MULT else 1
		local target = base * mult
		if math.abs(hum.WalkSpeed - target) > 0.01 then
			hum.WalkSpeed = target
		end
	end

	-- wall slide: hug a wall while falling to slow down
	local v = root.AssemblyLinearVelocity
	local wallSliding = false
	if not onGround and v.Y < WALL_SLIDE_VY and moving then
		local wall = findWall()
		if wall and hum.MoveDirection:Dot(-wall.Normal) > 0.3 then
			root.AssemblyLinearVelocity = Vector3.new(v.X, WALL_SLIDE_VY, v.Z)
			wallSliding = true
		end
	end

	camera.FieldOfView += ((if sprinting or sliding then SPRINT_FOV else BASE_FOV) - camera.FieldOfView) * math.min(1, dt * 8)

	stamina = math.min(stamina, STAMINA_MAX * staminaMult())
	local frac = stamina / (STAMINA_MAX * staminaMult())
	barFill.Size = UDim2.fromScale(frac, 1)
	barFill.BackgroundColor3 = if exhausted then Color3.fromRGB(240, 90, 80)
		elseif frac < 0.3 then Color3.fromRGB(250, 190, 60)
		else Color3.fromRGB(90, 210, 255)
	local mode = if sliding then "SLIDE TACKLE"
		elseif crawling then "ARMY CRAWL"
		elseif flipping then "FLIP"
		elseif wallSliding then "WALL SLIDE"
		elseif sprinting then "SPRINT"
		elseif exhausted then "OUT OF BREATH"
		else "JOG"
	modeLabel.Text = string.format("%s  %d%%", mode, math.floor(frac * 100 + 0.5))
end)
