-- Account and per-hero XP, level-ups, and match/training progression hooks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared.Economy)
local EconomyRemotes = require(Shared.EconomyRemotes)

local DataService = require(script.Parent.DataService)
local EconomyLogic = require(script.Parent.EconomyLogic)
local MissionService = require(script.Parent.MissionService)

local ProgressionService = {}

local RewardNotice = EconomyRemotes.getEvent("RewardNotice")

local healRemainder = {} -- [Player] -> number
local objectiveRemainder = {} -- [Player] -> number
local objMissionRemainder = {} -- [Player] -> number
local started = false

local function resolveHeroId(player: Player, heroId: string?): string?
	if type(heroId) == "string" and heroId ~= "" then
		return heroId
	end
	local attr = player:GetAttribute("Hero")
	return if type(attr) == "string" and attr ~= "" then attr else nil
end

local function applyAndSync(player: Player, heroId: string?, rewards, noticeKind: string?)
	local profile = DataService.getProfile(player)
	if not profile then
		return nil
	end

	local summary = EconomyLogic.grantProgress(profile, heroId, rewards)
	DataService.markDirty(player)
	DataService.syncAttributes(player)

	if player.Parent == Players then
		if summary.accountLevelsGained > 0 then
			RewardNotice:FireClient(player, {
				kind = "AccountLevelUp",
				arabic = "ارتفع مستوى حسابك إلى " .. tostring(summary.accountLevel),
				newLevel = summary.accountLevel,
			})
		end
		if summary.heroLevelsGained > 0 and heroId then
			RewardNotice:FireClient(player, {
				kind = "HeroLevelUp",
				heroId = heroId,
				arabic = "ارتفع مستوى البطل إلى " .. tostring(summary.heroLevel),
				newLevel = summary.heroLevel,
			})
		end
		if noticeKind and (rewards.coins or 0) > 0 then
			RewardNotice:FireClient(player, {
				kind = noticeKind,
				arabic = "تمت إضافة المكافأة",
				coins = rewards.coins,
				accountXp = rewards.accountXp,
				heroId = heroId,
				heroXp = rewards.heroXp,
			})
		end
	end
	return summary
end

function ProgressionService.onKill(player: Player, heroId: string?)
	if not DataService.isLoaded(player) then
		return
	end
	local resolved = resolveHeroId(player, heroId)
	applyAndSync(player, resolved, Economy.Rewards.kill)
	MissionService.recordEvent(player, "kill", 1)
end

function ProgressionService.onAssist(player: Player, heroId: string?)
	if not DataService.isLoaded(player) then
		return
	end
	local resolved = resolveHeroId(player, heroId)
	applyAndSync(player, resolved, Economy.Rewards.assist)
	MissionService.recordEvent(player, "assist", 1)
end

function ProgressionService.onHeal(player: Player, amount: number, heroId: string?)
	if not DataService.isLoaded(player) or type(amount) ~= "number" or amount <= 0 then
		return
	end
	local resolved = resolveHeroId(player, heroId)
	local total = (healRemainder[player] or 0) + amount
	local chunks = math.floor(total / 1000)
	healRemainder[player] = total - chunks * 1000

	if chunks > 0 then
		local base = Economy.Rewards.healPer1000
		applyAndSync(player, resolved, {
			coins = base.coins * chunks,
			accountXp = base.accountXp * chunks,
			heroXp = base.heroXp * chunks,
		})
	end
	MissionService.recordEvent(player, "heal", math.floor(amount))
end

function ProgressionService.onObjectiveTime(player: Player, seconds: number, heroId: string?)
	if not DataService.isLoaded(player) or type(seconds) ~= "number" or seconds <= 0 then
		return
	end
	local resolved = resolveHeroId(player, heroId)
	local total = (objectiveRemainder[player] or 0) + seconds
	local chunks = math.floor(total / 10)
	objectiveRemainder[player] = total - chunks * 10

	if chunks > 0 then
		local base = Economy.Rewards.objectivePer10s
		applyAndSync(player, resolved, {
			coins = base.coins * chunks,
			accountXp = base.accountXp * chunks,
			heroXp = base.heroXp * chunks,
		})
	end
	local missionTotal = (objMissionRemainder[player] or 0) + seconds
	local wholeSeconds = math.floor(missionTotal)
	objMissionRemainder[player] = missionTotal - wholeSeconds
	if wholeSeconds > 0 then
		MissionService.recordEvent(player, "objectiveTime", wholeSeconds)
	end
end

function ProgressionService.onMatchEnd(player: Player, won: boolean, heroId: string?)
	if not DataService.isLoaded(player) then
		return
	end
	local resolved = resolveHeroId(player, heroId)
	local outcomeReward = if won then Economy.Rewards.matchWin else Economy.Rewards.matchLoss
	local played = Economy.Rewards.matchPlayed

	applyAndSync(player, resolved, {
		coins = outcomeReward.coins + played.coins,
		accountXp = outcomeReward.accountXp + played.accountXp,
		heroXp = outcomeReward.heroXp + played.heroXp,
	}, "MatchReward")

	MissionService.recordEvent(player, "matchPlayed", 1)
	if won then
		MissionService.recordEvent(player, "matchWin", 1)
	end
end

function ProgressionService.onTrainingActivity(player: Player, heroId: string?)
	local profile = DataService.getProfile(player)
	if not profile then
		return { capped = true }
	end

	local resolved = resolveHeroId(player, heroId)
	local result = EconomyLogic.applyTrainingActivity(profile, resolved, os.time())
	if not result.capped then
		DataService.markDirty(player)
		DataService.syncAttributes(player)
		if player.Parent == Players then
			RewardNotice:FireClient(player, {
				kind = "TrainingReward",
				arabic = "مكافأة التدريب",
				coins = result.coinsAdded,
				accountXp = Economy.Rewards.trainingActivity.accountXp,
				heroId = resolved,
				heroXp = Economy.Rewards.trainingActivity.heroXp,
			})
		end
	end
	MissionService.recordEvent(player, "trainingActivity", 1)
	return result
end

function ProgressionService.start()
	if started then
		return
	end
	started = true

	Players.PlayerRemoving:Connect(function(player)
		healRemainder[player] = nil
		objectiveRemainder[player] = nil
		objMissionRemainder[player] = nil
	end)
end

return ProgressionService
