-- Sends on-screen messages to a player's HUD.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local remote = ReplicatedStorage.Remotes.Notify :: RemoteEvent

local Notify = {}

-- style: nil (normal toast) | "big" (centre banner, e.g. chest reveal / floor cleared)
function Notify.Send(player: Player, text: string, color: Color3?, style: string?)
	remote:FireClient(player, text, color or Color3.new(1, 1, 1), style)
end

function Notify.Error(player: Player, text: string)
	remote:FireClient(player, text, Color3.fromRGB(255, 110, 110), nil)
end

return Notify
