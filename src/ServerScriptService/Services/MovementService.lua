-- Relays each player's movement pose (crawl / slide / flip) as a character attribute
-- so every client can pose other players too (movement itself is client-driven).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementService = {}

function MovementService.Init()
	-- while crawling, only the HumanoidRootPart collides; the tipped-over body is visual only
	local PhysicsService = game:GetService("PhysicsService")
	if not PhysicsService:IsCollisionGroupRegistered("Crawling") then
		PhysicsService:RegisterCollisionGroup("Crawling")
	end
	PhysicsService:CollisionGroupSetCollidable("Crawling", "Default", false)
	PhysicsService:CollisionGroupSetCollidable("Crawling", "Crawling", false)
	local remote = ReplicatedStorage.Remotes.MoveState :: RemoteEvent
	local allowed = { none = true, crawl = true, slide = true, flip = true }
	remote.OnServerEvent:Connect(function(player: Player, pose: any)
		if typeof(pose) ~= "string" or not allowed[pose] then
			return
		end
		local char = player.Character
		if char then
			char:SetAttribute("Pose", pose)
		end
	end)
end

return MovementService
