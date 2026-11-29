local door = script.Parent
local busy = false
for _, a in door:GetChildren() do
	local pp = a:FindFirstChildOfClass("ProximityPrompt")
	if pp then
		pp.Triggered:Connect(function()
			if busy then return end
			busy = true
			for _, p in door:GetChildren() do if p.Name == "DoorLeaf" then p.CanCollide = false p.Transparency = 0.9 end end
			task.wait(3)
			for _, p in door:GetChildren() do if p.Name == "DoorLeaf" then p.CanCollide = true p.Transparency = p:GetAttribute("ClosedTransparency") or 0.5 end end
			busy = false
		end)
	end
end
