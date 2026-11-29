-- 2.11 key card doors. Opens from outside if the player holds a Tool whose name contains "keycard"
-- (Backpack or equipped) or has the attribute HasKeycard = true. Inside readers always open.
local room = script.Parent
local Notify
pcall(function() Notify = require(game.ServerScriptService.Services.Notify) end)
local OPEN_TIME = 3
local function hasCard(player)
	if player:GetAttribute("HasKeycard") then return true end
	for _, holder in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		if holder then
			for _, t in holder:GetChildren() do
				if t:IsA("Tool") and t.Name:lower():gsub("%s", ""):find("keycard") then return true end
			end
		end
	end
	return false
end
for _, door in room:GetChildren() do
	if door:IsA("Model") and door.Name:match("^KeycardDoor") then
		local busy = false
		local function setLights(c) for _, p in door:GetChildren() do if p.Name:match("^ReaderLight") then p.Color = c end end end
		local function open()
			if busy then return end
			busy = true
			setLights(Color3.fromRGB(40, 220, 80))
			for _, p in door:GetChildren() do if p.Name == "DoorLeaf" then p.CanCollide = false p.Transparency = 0.9 end end
			task.wait(OPEN_TIME)
			for _, p in door:GetChildren() do if p.Name == "DoorLeaf" then p.CanCollide = true p.Transparency = p:GetAttribute("ClosedTransparency") or 0.5 end end
			setLights(Color3.fromRGB(220, 40, 40))
			busy = false
		end
		for _, reader in door:GetChildren() do
			local pp = reader:FindFirstChildOfClass("ProximityPrompt")
			if reader.Name == "CardReader" and pp then
				pp.Triggered:Connect(function(player)
					if reader:GetAttribute("Side") == "Inside" or hasCard(player) then
						open()
					else
						if Notify then pcall(Notify.Error, player, "You need a key card to get into 2.11") end
						setLights(Color3.fromRGB(255, 150, 0)) task.wait(0.6) if not busy then setLights(Color3.fromRGB(220, 40, 40)) end
					end
				end)
			end
		end
	end
end
