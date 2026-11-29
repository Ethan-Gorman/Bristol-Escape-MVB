local door = script.Parent
local busy = false
for _, a in door:GetDescendants() do
	if a:IsA("ProximityPrompt") then
		a.Triggered:Connect(function()
			if busy then return end
			busy = true
			for _, p in door:GetChildren() do if p.Name == "DoorLeaf" then p.CanCollide = false p.Transparency = math.max(p.Transparency, 0.85) end end
			task.wait(3)
			for _, p in door:GetChildren() do if p.Name == "DoorLeaf" then p.CanCollide = true p.Transparency = p:GetAttribute("ClosedTransparency") or 0 end end
			busy = false
		end)
	end
end
