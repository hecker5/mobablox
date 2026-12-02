-- Creates (server) or waits for (client) all RemoteEvents used by KAFU.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "KafuRemotes"

local EVENTS = {
	"PickHero", -- client -> server: heroId
	"UseAbility", -- client -> server: slot, phase, aimOrigin, aimDirection
	"AbilityState", -- server -> client: cooldown/charges info for one slot
	"Impulse", -- server -> client: velocity to apply to own character (knockback/pull)
	"HitMarker", -- server -> client: damage/heal feedback
	"KillFeed", -- server -> all
	"MatchEnd", -- server -> all
	"Effect", -- server -> all: visual effect name + data
	"Notify", -- server -> client: short message
	"TestCommand", -- client -> server: test mode commands ("ult")
	"KillConfirm", -- server -> killer: multi-kill / streak info for the "كفو!" popup
	"ReturnToMenu", -- client -> server: leave the map for the main menu (removes the hero)
}

local Remotes = {}

local folder
if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	for _, name in EVENTS do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

function Remotes.get(name: string): RemoteEvent
	local remote = folder:FindFirstChild(name)
	if remote then
		return remote
	end
	return folder:WaitForChild(name)
end

return Remotes
