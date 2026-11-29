-- Swings the reception door open into the room, then closes it after a few seconds.
local TweenService = game:GetService("TweenService")
local model = script.Parent
local leaf = model.DoorLeaf
local hinge = model.Hinge
local closed = leaf.CFrame
local offset = hinge.CFrame:ToObjectSpace(closed)
local openCF = hinge.CFrame * CFrame.Angles(0, math.rad(-95), 0) * offset
local isOpen, busy = false, false
local function set(open)
	local t = TweenService:Create(leaf, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { CFrame = open and openCF or closed })
	t:Play()
	isOpen = open
	for _, a in model:GetChildren() do
		local p = a:FindFirstChildOfClass("ProximityPrompt")
		if p then p.ActionText = open and "Close door" or "Open door" end
	end
end
for _, a in model:GetChildren() do
	local p = a:FindFirstChildOfClass("ProximityPrompt")
	if p then
		p.Triggered:Connect(function()
			if busy then return end
			busy = true
			set(not isOpen)
			task.wait(0.6)
			busy = false
			if isOpen then
				task.delay(6, function() if isOpen and not busy then set(false) end end)
			end
		end)
	end
end
