-- Creates (server) or waits for (client) all RemoteFunctions and RemoteEvents
-- used by the economy, progression, shop, and missions backend.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "KafuEconomyRemotes"

local FUNCTIONS = {
	"BuyHero", -- client -> server: heroId -> { ok, reason, arabic, price, coins }
	"ClaimMission", -- client -> server: slotType ("daily"|"weekly"), index -> { ok, reason, arabic, rewards, snapshot }
	"RerollMission", -- client -> server: index -> { ok, reason, arabic, snapshot }
	"GetMissions", -- client -> server -> mission snapshot
	"GetShopCatalog", -- client -> server -> hero offers + dev product packs
}

local EVENTS = {
	"MissionsUpdated", -- server -> client: mission snapshot
	"RewardNotice", -- server -> client: { kind, arabic, coins?, gems?, accountXp?, heroId?, heroXp?, newLevel? }
}

local EconomyRemotes = {}

local folder
if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	for _, name in FUNCTIONS do
		if not folder:FindFirstChild(name) then
			local rf = Instance.new("RemoteFunction")
			rf.Name = name
			rf.Parent = folder
		end
	end
	for _, name in EVENTS do
		if not folder:FindFirstChild(name) then
			local re = Instance.new("RemoteEvent")
			re.Name = name
			re.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

function EconomyRemotes.getFunction(name: string): RemoteFunction
	local remote = folder:FindFirstChild(name)
	if remote and remote:IsA("RemoteFunction") then
		return remote
	end
	return folder:WaitForChild(name) :: RemoteFunction
end

function EconomyRemotes.getEvent(name: string): RemoteEvent
	local remote = folder:FindFirstChild(name)
	if remote and remote:IsA("RemoteEvent") then
		return remote
	end
	return folder:WaitForChild(name) :: RemoteEvent
end

return EconomyRemotes
