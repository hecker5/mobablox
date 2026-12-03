-- Daily and weekly missions service (UTC+3 Asia/Riyadh midnight resets).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyRemotes = require(Shared.EconomyRemotes)

local DataService = require(script.Parent.DataService)
local EconomyLogic = require(script.Parent.EconomyLogic)

local MissionService = {}

local ACTION_DEBOUNCE = 0.25

local GetMissions = EconomyRemotes.getFunction("GetMissions")
local ClaimMission = EconomyRemotes.getFunction("ClaimMission")
local RerollMission = EconomyRemotes.getFunction("RerollMission")
local MissionsUpdated = EconomyRemotes.getEvent("MissionsUpdated")
local RewardNotice = EconomyRemotes.getEvent("RewardNotice")

local lastActionAt = {}
local started = false

local function pushSnapshot(player: Player, profile)
	if player.Parent == Players and profile then
		MissionsUpdated:FireClient(player, EconomyLogic.buildMissionSnapshot(profile, os.time()))
	end
end

function MissionService.getSnapshot(player: Player)
	local profile = DataService.getProfile(player)
	if not profile then
		return nil
	end
	local changed = EconomyLogic.refreshMissions(profile, os.time())
	if changed then
		DataService.markDirty(player)
	end
	return EconomyLogic.buildMissionSnapshot(profile, os.time())
end

function MissionService.recordEvent(player: Player, eventName: string, amount: number)
	local profile = DataService.getProfile(player)
	if not profile or type(amount) ~= "number" or amount <= 0 then
		return
	end

	local completed = EconomyLogic.recordMissionEvent(profile, eventName, amount, os.time())
	DataService.markDirty(player)
	pushSnapshot(player, profile)

	for _, info in completed do
		if player.Parent == Players then
			RewardNotice:FireClient(player, {
				kind = "MissionCompleted",
				id = info.id,
				arabic = "اكتملت المهمة: " .. info.arabic,
			})
		end
	end
end

function MissionService.claim(player: Player, slotType: string, index: number)
	local profile = DataService.getProfile(player)
	if not profile then
		return { ok = false, reason = "ProfileNotLoaded", arabic = "جاري تحميل بياناتك" }
	end

	local result = EconomyLogic.claimMission(profile, slotType, index, os.time())
	if result.ok then
		DataService.markDirty(player)
		DataService.syncAttributes(player)
		local snapshot = EconomyLogic.buildMissionSnapshot(profile, os.time())
		result.snapshot = snapshot
		MissionsUpdated:FireClient(player, snapshot)
		RewardNotice:FireClient(player, {
			kind = "MissionClaimed",
			arabic = result.arabic,
			coins = result.rewards.coins,
			gems = result.rewards.gems,
			accountXp = result.rewards.accountXp,
		})
	end
	return result
end

function MissionService.reroll(player: Player, index: number)
	local profile = DataService.getProfile(player)
	if not profile then
		return { ok = false, reason = "ProfileNotLoaded", arabic = "جاري تحميل بياناتك" }
	end

	local result = EconomyLogic.rerollDailyMission(profile, index, os.time())
	if result.ok then
		DataService.markDirty(player)
		local snapshot = EconomyLogic.buildMissionSnapshot(profile, os.time())
		result.snapshot = snapshot
		MissionsUpdated:FireClient(player, snapshot)
	end
	return result
end

function MissionService.start()
	if started then
		return
	end
	started = true

	DataService.onProfileLoaded(function(player, profile)
		local changed = EconomyLogic.refreshMissions(profile, os.time())
		if changed then
			DataService.markDirty(player)
		end
		pushSnapshot(player, profile)
	end)

	GetMissions.OnServerInvoke = function(player: Player)
		return MissionService.getSnapshot(player)
	end

	ClaimMission.OnServerInvoke = function(player: Player, slotType, index)
		if (slotType ~= "daily" and slotType ~= "weekly") or typeof(index) ~= "number" or index % 1 ~= 0 or index < 1 then
			return { ok = false, reason = "InvalidInput", arabic = "طلب غير صالح" }
		end
		local now = os.clock()
		if lastActionAt[player] and (now - lastActionAt[player]) < ACTION_DEBOUNCE then
			return { ok = false, reason = "RateLimited", arabic = "انتظر لحظة" }
		end
		lastActionAt[player] = now
		return MissionService.claim(player, slotType, index)
	end

	RerollMission.OnServerInvoke = function(player: Player, index)
		if typeof(index) ~= "number" or index % 1 ~= 0 or index < 1 then
			return { ok = false, reason = "InvalidInput", arabic = "طلب غير صالح" }
		end
		local now = os.clock()
		if lastActionAt[player] and (now - lastActionAt[player]) < ACTION_DEBOUNCE then
			return { ok = false, reason = "RateLimited", arabic = "انتظر لحظة" }
		end
		lastActionAt[player] = now
		return MissionService.reroll(player, index)
	end

	Players.PlayerRemoving:Connect(function(player)
		lastActionAt[player] = nil
	end)
end

return MissionService
