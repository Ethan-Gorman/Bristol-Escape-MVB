-- Stage flow: lift doors in the foyer, checkpoints, finish pads, kill bricks and obby hazards.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local Notify = require(script.Parent.Notify)
local Stages = require(ReplicatedStorage.Shared.Config.Stages)

local StageService = {}

local stageById = {}
local stageIndex = {}
for i, s in Stages do
	stageById[s.id] = s
	stageIndex[s.id] = i
end
StageService.ById = stageById

type Checkpoint = { stage: string, index: number, cframe: CFrame }
local checkpoints: { [Player]: Checkpoint } = {}
local finishDebounce: { [Player]: number } = {}

local function playerFromHit(hit: BasePart): (Player?, Humanoid?)
	local model = hit:FindFirstAncestorOfClass("Model")
	if not model then
		return nil, nil
	end
	local player = Players:GetPlayerFromCharacter(model)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not player or not hum or hum.Health <= 0 then
		return nil, nil
	end
	return player, hum
end
StageService.PlayerFromHit = playerFromHit

-- Characters are physics-owned by their client, so pushes are applied client-side.
local impulseRemote = ReplicatedStorage.Remotes.Impulse :: RemoteEvent
function StageService.Push(player: Player, velocity: Vector3)
	impulseRemote:FireClient(player, velocity)
end

function StageService.IsUnlocked(player: Player, stageId: string): (boolean, string?)
	local i = stageIndex[stageId]
	if not i then
		return false, "Unknown stage"
	end
	local data = DataService.Get(player)
	if not data then
		return false, "Still loading your data..."
	end
	if i > 1 then
		local prev = Stages[i - 1]
		if not data.Cleared[prev.id] then
			return false, "Clear " .. prev.title .. " first"
		end
	end
	local s = Stages[i]
	if DataService.GetSkillCount(player) < s.requiresSkills then
		return false, string.format("Needs %d skills learned - press K for the Degree Planner", s.requiresSkills)
	end
	return true, nil
end

function StageService.Teleport(player: Player, cf: CFrame)
	local char = player.Character
	if char then
		char:PivotTo(cf)
	end
end

function StageService.SetCheckpoint(player: Player, stageId: string, index: number, cf: CFrame)
	checkpoints[player] = { stage = stageId, index = index, cframe = cf }
	player:SetAttribute("CurrentStage", stageId)
end

function StageService.GetCurrentStage(player: Player): string?
	local cp = checkpoints[player]
	return cp and cp.stage
end

function StageService.EnterStage(player: Player, stageId: string): boolean
	local ok, why = StageService.IsUnlocked(player, stageId)
	if not ok then
		Notify.Error(player, why or "Locked")
		return false
	end
	local s = stageById[stageId]
	local area = workspace.Stages:FindFirstChild(s.area)
	local start = area and area:FindFirstChild("Start") :: BasePart?
	if not start then
		Notify.Error(player, s.title .. " isn't built yet")
		return false
	end
	StageService.SetCheckpoint(player, stageId, 0, start.CFrame)
	StageService.Teleport(player, start.CFrame)
	Notify.Send(player, s.title .. ": " .. s.name, Color3.fromRGB(255, 210, 80), "big")
	return true
end

function StageService.ReturnToFoyer(player: Player)
	checkpoints[player] = nil
	player:SetAttribute("CurrentStage", nil)
	local rp = workspace.MVB.Interior.Hall.ReturnPoint :: BasePart
	StageService.Teleport(player, rp.CFrame + Vector3.new(0, 3, 0))
end

function StageService.CompleteStage(player: Player, stageId: string)
	local s = stageById[stageId]
	if not s then
		return
	end
	local first = DataService.MarkCleared(player, stageId)
	local reward = if first then s.reward else s.repeatReward
	DataService.AddGold(player, reward)
	if first then
		local credits = s.credits or (if s.kind == "Boss" then 2 else 1)
		Notify.Send(player, string.format("+%d skill credit%s - press K to open the Degree Planner", credits, if credits == 1 then "" else "s"), Color3.fromRGB(240, 200, 80))
	end
	local msg = if first then "%s CLEARED!  +%d gold" else "%s cleared again  +%d gold"
	Notify.Send(player, string.format(msg, s.title, reward), Color3.fromRGB(80, 255, 140), "big")
	local nextStage = Stages[stageIndex[stageId] + 1]
	if first and nextStage then
		local extra = if nextStage.requiresSkills > 0
			then string.format(" (needs %d skills)", nextStage.requiresSkills)
			else ""
		Notify.Send(player, "New lift unlocked: " .. nextStage.title .. extra, Color3.fromRGB(255, 210, 80))
	end
end

-- Hazards ------------------------------------------------------------------

local function setupKillBrick(part: BasePart)
	part.Touched:Connect(function(hit)
		local _, hum = playerFromHit(hit)
		if hum then
			hum.Health = 0
		end
	end)
end

local function setupCheckpoint(part: BasePart)
	part.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if not player then
			return
		end
		local stageId = part:GetAttribute("Stage")
		local idx = part:GetAttribute("Index") or 0
		local cp = checkpoints[player]
		if not cp or cp.stage ~= stageId or cp.index >= idx then
			return
		end
		StageService.SetCheckpoint(player, stageId, idx, part.CFrame + Vector3.new(0, 3, 0))
		Notify.Send(player, "Checkpoint " .. idx .. " reached", Color3.fromRGB(120, 220, 255))
		part.Color = Color3.fromRGB(80, 220, 255)
	end)
end

local function setupFinish(part: BasePart)
	part.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if not player then
			return
		end
		local stageId = part:GetAttribute("Stage")
		local cp = checkpoints[player]
		if not cp or cp.stage ~= stageId then
			return
		end
		if (finishDebounce[player] or 0) > os.clock() then
			return
		end
		finishDebounce[player] = os.clock() + 3
		StageService.CompleteStage(player, stageId)
		task.delay(1.5, StageService.ReturnToFoyer, player)
	end)
end

type Mover = { align: AlignPosition, origin: Vector3, offset: Vector3, period: number }
local movers: { Mover } = {}
local spinners: { { part: BasePart, origin: CFrame, speed: number } } = {}

local function setupMover(part: BasePart)
	local origin = part.Position
	local offset = part:GetAttribute("Offset") or Vector3.new(10, 0, 0)
	local period = part:GetAttribute("Period") or 4
	local att = Instance.new("Attachment")
	att.Parent = part
	local align = Instance.new("AlignPosition")
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.MaxForce = 1e8
	align.MaxVelocity = math.huge
	align.Responsiveness = 60
	align.Position = origin
	align.Parent = part
	local orient = Instance.new("AlignOrientation")
	orient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orient.Attachment0 = att
	orient.RigidityEnabled = true
	orient.CFrame = part.CFrame.Rotation
	orient.Parent = part
	part.Anchored = false
	part:SetNetworkOwner(nil)
	table.insert(movers, { align = align, origin = origin, offset = offset, period = period })
end

local function setupFade(part: BasePart)
	local busy = false
	local baseTransparency = part.Transparency
	part.Touched:Connect(function(hit)
		if busy or not playerFromHit(hit) then
			return
		end
		busy = true
		local fade = TweenService:Create(part, TweenInfo.new(0.6), { Transparency = 0.85 })
		fade:Play()
		fade.Completed:Wait()
		part.CanCollide = false
		task.wait(2)
		part.CanCollide = true
		part.Transparency = baseTransparency
		busy = false
	end)
end

-- Trolls ---------------------------------------------------------------------
-- Each one costs at most a fall into the lava (back to your last checkpoint).

local trollTaunt: { [Player]: number } = {}
local function taunt(player: Player, text: string)
	if (trollTaunt[player] or 0) > os.clock() then
		return
	end
	trollTaunt[player] = os.clock() + 3
	Notify.Send(player, text, Color3.fromRGB(255, 120, 200))
end

-- looks solid, isn't
local function setupTrollFake(part: BasePart)
	local model = part:FindFirstAncestorOfClass("Model")
	local root = if model and model.Parent and model.Parent:IsA("Folder") then model else part
	for _, p in (if root:IsA("Model") then root:GetDescendants() else { root }) do
		if p:IsA("BasePart") then
			p.CanCollide = false
		end
	end
	part.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if player then
			taunt(player, "Gotcha! That one wasn't real.")
		end
	end)
end

-- fake checkpoint that flings you back
local function setupTrollFling(part: BasePart)
	local debounce: { [Player]: number } = {}
	part.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if not player or (debounce[player] or 0) > os.clock() then
			return
		end
		debounce[player] = os.clock() + 1.5
		StageService.Push(player, part:GetAttribute("FlingVelocity") or Vector3.new(0, 60, 0))
		taunt(player, "That's no checkpoint. YEET.")
	end)
end

-- slippery surface: shoves you off shortly after you land
local function setupTrollSlippery(part: BasePart)
	part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1)
	local debounce: { [Player]: number } = {}
	part.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if not player or (debounce[player] or 0) > os.clock() then
			return
		end
		debounce[player] = os.clock() + 2
		task.wait(0.35)
		local dir = part:GetAttribute("SlideDir") or Vector3.new(0, 0, 1)
		StageService.Push(player, dir * 38 + Vector3.new(0, 8, 0))
		taunt(player, "Should've read the sign.")
	end)
end

-- collapses shortly after you step on it, then resets
local function setupTrollCollapse(part: BasePart)
	local home = part.CFrame
	local busy = false
	part.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if busy or not player then
			return
		end
		busy = true
		task.wait(0.4)
		taunt(player, "Health and safety would like a word.")
		part.CanCollide = false
		local drop = TweenService:Create(part, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = home * CFrame.new(0, -14, 0) * CFrame.Angles(math.rad(25), 0, math.rad(10)),
		})
		drop:Play()
		task.wait(3)
		part.CFrame = home
		part.CanCollide = true
		busy = false
	end)
end

local function onCharacterAdded(player: Player, char: Model)
	local root = char:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	task.wait() -- let the default spawn placement happen first
	local cp = checkpoints[player]
	if cp then
		char:PivotTo(cp.cframe)
	end
end

local function forTag(tag: string, fn: (any) -> ())
	for _, inst in CollectionService:GetTagged(tag) do
		task.spawn(fn, inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(fn)
end

function StageService.Init()
	forTag("KillBrick", setupKillBrick)
	forTag("Checkpoint", setupCheckpoint)
	forTag("FinishPad", setupFinish)
	forTag("MovingPlatform", setupMover)
	forTag("FadePlatform", setupFade)
	forTag("TrollFake", setupTrollFake)
	forTag("TrollFling", setupTrollFling)
	forTag("TrollSlippery", setupTrollSlippery)
	forTag("TrollCollapse", setupTrollCollapse)
	forTag("Spinner", function(part: BasePart)
		table.insert(spinners, { part = part, origin = part.CFrame, speed = part:GetAttribute("Speed") or 90 })
	end)
	forTag("LiftPrompt", function(prompt: ProximityPrompt)
		prompt.Triggered:Connect(function(player)
			local stageId = prompt.Parent and prompt.Parent:GetAttribute("Stage")
			if stageId then
				StageService.EnterStage(player, stageId)
			end
		end)
	end)
	forTag("ExitPrompt", function(prompt: ProximityPrompt)
		prompt.Triggered:Connect(StageService.ReturnToFoyer)
	end)

	-- Lift level menu: the client sends the chosen stage; the server re-checks unlock + distance.
	local liftGo = ReplicatedStorage.Remotes:FindFirstChild("LiftGo") :: RemoteEvent?
	if liftGo then
		liftGo.OnServerEvent:Connect(function(player: Player, stageId: any)
			if typeof(stageId) ~= "string" or not stageById[stageId] then
				return
			end
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			local near = false
			for _, lift in CollectionService:GetTagged("Lift") do
				if lift:IsA("BasePart") and (lift.Position - root.Position).Magnitude < 20 then
					near = true
					break
				end
			end
			if near then
				StageService.EnterStage(player, stageId)
			end
		end)
	end

	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	local lastSpinnerCheck = 0
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		for _, m in movers do
			m.align.Position = m.origin + m.offset * math.sin(t * 2 * math.pi / m.period)
		end
		local checkHits = t - lastSpinnerCheck > 0.1
		if checkHits then
			lastSpinnerCheck = t
		end
		for _, s in spinners do
			s.part.CFrame = s.origin * CFrame.Angles(0, math.rad(t * s.speed), 0)
			if checkHits then
				for _, hit in workspace:GetPartsInPart(s.part, overlap) do
					local _, hum = playerFromHit(hit)
					if hum then
						hum.Health = 0
					end
				end
			end
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(char)
			onCharacterAdded(player, char)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(char)
			onCharacterAdded(player, char)
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		checkpoints[player] = nil
		finishDebounce[player] = nil
		trollTaunt[player] = nil
	end)
end

return StageService
