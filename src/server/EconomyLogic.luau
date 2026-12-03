-- Pure business logic for player profiles, session locks, shop purchases,
-- Robux receipts, progression XP, and daily/weekly missions (Lune-testable).

local Economy
if game then
	Economy = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Economy"))
else
	Economy = require("../shared/Economy")
end

local EconomyLogic = {}

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[deepCopy(k)] = deepCopy(v)
	end
	return copy
end
EconomyLogic.deepCopy = deepCopy

local function defaultHeroProgress()
	return { level = 1, xp = 0 }
end

local function ensureBaseFields(profile, now: number)
	profile.version = Economy.ProfileVersion
	profile.coins = if type(profile.coins) == "number" then math.max(0, math.floor(profile.coins)) else Economy.StartingCoins
	profile.gems = if type(profile.gems) == "number" then math.max(0, math.floor(profile.gems)) else Economy.StartingGems

	if type(profile.ownedHeroes) ~= "table" then
		profile.ownedHeroes = {}
	end
	for heroId, isFree in Economy.FreeHeroes do
		if isFree then
			profile.ownedHeroes[heroId] = true
		end
	end

	if type(profile.account) ~= "table" then
		profile.account = { level = 1, xp = 0 }
	else
		profile.account.level = if type(profile.account.level) == "number"
			then math.clamp(math.floor(profile.account.level), 1, Economy.MaxAccountLevel)
			else 1
		profile.account.xp = if type(profile.account.xp) == "number" then math.max(0, math.floor(profile.account.xp)) else 0
	end

	if type(profile.heroes) ~= "table" then
		profile.heroes = {}
	end
	for _, heroId in Economy.HeroOrder do
		local entry = profile.heroes[heroId]
		if type(entry) ~= "table" then
			profile.heroes[heroId] = defaultHeroProgress()
		else
			entry.level = if type(entry.level) == "number"
				then math.clamp(math.floor(entry.level), 1, Economy.MaxHeroLevel)
				else 1
			entry.xp = if type(entry.xp) == "number" then math.max(0, math.floor(entry.xp)) else 0
		end
	end

	if type(profile.missions) ~= "table" then
		profile.missions = {
			dayId = -1,
			weekId = -1,
			rerollsUsed = 0,
			daily = {},
			weekly = {},
		}
	else
		profile.missions.dayId = if type(profile.missions.dayId) == "number" then profile.missions.dayId else -1
		profile.missions.weekId = if type(profile.missions.weekId) == "number" then profile.missions.weekId else -1
		profile.missions.rerollsUsed = if type(profile.missions.rerollsUsed) == "number"
			then math.max(0, math.floor(profile.missions.rerollsUsed))
			else 0
		if type(profile.missions.daily) ~= "table" then
			profile.missions.daily = {}
		end
		if type(profile.missions.weekly) ~= "table" then
			profile.missions.weekly = {}
		end
	end

	if type(profile.training) ~= "table" then
		profile.training = { dayId = Economy.getRiyadhDayId(now), claims = 0 }
	else
		profile.training.dayId = if type(profile.training.dayId) == "number"
			then profile.training.dayId
			else Economy.getRiyadhDayId(now)
		profile.training.claims = if type(profile.training.claims) == "number"
			then math.max(0, math.floor(profile.training.claims))
			else 0
	end

	if type(profile.processedReceipts) ~= "table" then
		profile.processedReceipts = {}
	end
	if type(profile.receiptOrder) ~= "table" then
		profile.receiptOrder = {}
	end
	if type(profile.settings) ~= "table" then
		profile.settings = {}
	end
end

function EconomyLogic.newProfile(now: number?)
	local t = now or 0
	local profile = {}
	ensureBaseFields(profile, t)
	return profile
end

function EconomyLogic.migrateProfile(raw, now: number?)
	local t = now or 0
	if type(raw) ~= "table" then
		return EconomyLogic.newProfile(t)
	end
	local migrated = deepCopy(raw)
	local version = if type(migrated.version) == "number" then migrated.version else 0

	-- Future schema migrations plug in sequentially here:
	if version < 1 then
		migrated.version = 1
	end

	ensureBaseFields(migrated, t)
	return migrated
end

---------------------------------------------------------------------------
-- Session locking
---------------------------------------------------------------------------

-- Evaluates an UpdateAsync snapshot to acquire a session lock.
-- Returns: allowed (boolean), profileOrNil, stolen (boolean), previousJobId (string?)
function EconomyLogic.tryAcquireLock(existing, jobId: string, now: number, timeout: number?)
	local maxAge = timeout or Economy.LOCK_TIMEOUT
	local lock = if type(existing) == "table" and type(existing.sessionLock) == "table" then existing.sessionLock else nil
	local stolen = false
	local prevJobId: string? = nil

	if lock and type(lock.jobId) == "string" and lock.jobId ~= "" and lock.jobId ~= jobId then
		local lockedAt = if type(lock.lockedAt) == "number" then lock.lockedAt else 0
		if (now - lockedAt) < maxAge then
			return false, nil, false, lock.jobId
		end
		stolen = true
		prevJobId = lock.jobId
	end

	local profile = EconomyLogic.migrateProfile(existing, now)
	profile.sessionLock = {
		jobId = jobId,
		lockedAt = now,
	}
	return true, profile, stolen, prevJobId
end

-- Validates lock ownership before writing during autosave or shutdown.
-- Returns: ok (boolean), dataToSaveOrNil
function EconomyLogic.prepareSave(existing, localProfile, jobId: string, now: number, releaseLock: boolean?)
	if type(existing) == "table" and type(existing.sessionLock) == "table" then
		local owner = existing.sessionLock.jobId
		if type(owner) == "string" and owner ~= "" and owner ~= jobId then
			return false, nil
		end
	end

	local data = EconomyLogic.migrateProfile(localProfile, now)
	if releaseLock then
		data.sessionLock = nil
	else
		data.sessionLock = {
			jobId = jobId,
			lockedAt = now,
		}
	end
	return true, data
end

---------------------------------------------------------------------------
-- Currencies & Hero Shop
---------------------------------------------------------------------------

function EconomyLogic.addCurrency(profile, currency: string, amount: number): (boolean, number)
	if type(amount) ~= "number" or amount <= 0 then
		return false, (if currency == "gems" then profile.gems else profile.coins) or 0
	end
	local add = math.floor(amount)
	if add <= 0 then
		return false, (if currency == "gems" then profile.gems else profile.coins) or 0
	end
	if currency == "coins" then
		profile.coins += add
		return true, profile.coins
	elseif currency == "gems" then
		profile.gems += add
		return true, profile.gems
	end
	return false, 0
end

function EconomyLogic.spendCurrency(profile, currency: string, amount: number): (boolean, number)
	if type(amount) ~= "number" or amount < 0 then
		return false, (if currency == "gems" then profile.gems else profile.coins) or 0
	end
	local cost = math.floor(amount)
	if currency == "coins" then
		if profile.coins < cost then
			return false, profile.coins
		end
		profile.coins -= cost
		return true, profile.coins
	elseif currency == "gems" then
		if profile.gems < cost then
			return false, profile.gems
		end
		profile.gems -= cost
		return true, profile.gems
	end
	return false, 0
end

function EconomyLogic.ownsHero(profile, heroId: string?): boolean
	if type(heroId) ~= "string" then
		return false
	end
	if Economy.isFreeHero(heroId) then
		return true
	end
	return type(profile.ownedHeroes) == "table" and profile.ownedHeroes[heroId] == true
end

function EconomyLogic.buyHero(profile, heroId: string)
	local offer = Economy.getHeroOffer(heroId)
	if not offer then
		return { ok = false, reason = "InvalidHero", arabic = "البطل غير موجود", price = 0, coins = profile.coins }
	end
	if EconomyLogic.ownsHero(profile, heroId) then
		return { ok = false, reason = "AlreadyOwned", arabic = "تملك هذا البطل مسبقاً", price = offer.price, coins = profile.coins }
	end
	if profile.coins < offer.price then
		return { ok = false, reason = "InsufficientCoins", arabic = "رصيدك من العملات لا يكفي", price = offer.price, coins = profile.coins }
	end

	profile.coins -= offer.price
	profile.ownedHeroes[heroId] = true
	return {
		ok = true,
		reason = "Purchased",
		arabic = "تم فتح البطل بنجاح",
		price = offer.price,
		coins = profile.coins,
	}
end

---------------------------------------------------------------------------
-- Idempotent Developer Product Receipts
---------------------------------------------------------------------------

local function recordReceipt(profile, purchaseId: string, now: number)
	profile.processedReceipts[purchaseId] = now
	table.insert(profile.receiptOrder, purchaseId)
	while #profile.receiptOrder > Economy.MaxProcessedReceipts do
		local oldest = table.remove(profile.receiptOrder, 1)
		if oldest then
			profile.processedReceipts[oldest] = nil
		end
	end
end

-- Returns: { status = "PurchaseGranted" | "NotProcessedYet", alreadyProcessed, reason, product? }
function EconomyLogic.processReceipt(profile, receiptInfo, now: number, productLookup: ((number) -> any)?)
	if not profile or type(receiptInfo) ~= "table" then
		return { status = "NotProcessedYet", alreadyProcessed = false, reason = "NoProfile" }
	end
	local purchaseId = receiptInfo.PurchaseId
	local productId = receiptInfo.ProductId
	if type(purchaseId) ~= "string" or purchaseId == "" then
		return { status = "NotProcessedYet", alreadyProcessed = false, reason = "InvalidPurchaseId" }
	end

	if profile.processedReceipts[purchaseId] ~= nil then
		return { status = "PurchaseGranted", alreadyProcessed = true, reason = "AlreadyProcessed" }
	end

	local lookup = productLookup or Economy.getDevProduct
	local product = lookup(productId)
	if not product then
		return { status = "NotProcessedYet", alreadyProcessed = false, reason = "UnknownProduct" }
	end

	local ok = EconomyLogic.addCurrency(profile, product.currency, product.amount)
	if not ok then
		return { status = "NotProcessedYet", alreadyProcessed = false, reason = "GrantFailed" }
	end

	recordReceipt(profile, purchaseId, now)
	return {
		status = "PurchaseGranted",
		alreadyProcessed = false,
		reason = "Granted",
		product = product,
	}
end

---------------------------------------------------------------------------
-- Progression (Account & Hero XP)
---------------------------------------------------------------------------

function EconomyLogic.grantProgress(profile, heroId: string?, rewards)
	rewards = rewards or {}
	local coinsEarned = math.max(0, math.floor(rewards.coins or 0))
	local gemsEarned = math.max(0, math.floor(rewards.gems or 0))
	local accountXpGain = math.max(0, math.floor(rewards.accountXp or 0))
	local heroXpGain = math.max(0, math.floor(rewards.heroXp or 0))

	profile.coins += coinsEarned
	profile.gems += gemsEarned

	local accLevel, accXp, _, accGained, accBonusCoins, accBonusGems = Economy.applyXp(
		profile.account.level,
		profile.account.xp,
		accountXpGain,
		Economy.MaxAccountLevel,
		Economy.accountXpForLevel,
		Economy.accountLevelReward
	)
	profile.account.level = accLevel
	profile.account.xp = accXp
	profile.coins += accBonusCoins
	profile.gems += accBonusGems

	local heroGained = 0
	local heroNewLevel: number? = nil
	local heroBonusCoins = 0
	local heroBonusGems = 0

	if type(heroId) == "string" and profile.heroes[heroId] and heroXpGain > 0 then
		local entry = profile.heroes[heroId]
		local hLevel, hXp, _, gained, bCoins, bGems = Economy.applyXp(
			entry.level,
			entry.xp,
			heroXpGain,
			Economy.MaxHeroLevel,
			Economy.heroXpForLevel,
			Economy.heroLevelReward
		)
		entry.level = hLevel
		entry.xp = hXp
		heroGained = gained
		heroNewLevel = hLevel
		heroBonusCoins = bCoins
		heroBonusGems = bGems
		profile.coins += bCoins
		profile.gems += bGems
	end

	return {
		coinsAdded = coinsEarned + accBonusCoins + heroBonusCoins,
		gemsAdded = gemsEarned + accBonusGems + heroBonusGems,
		accountLevelsGained = accGained,
		accountLevel = accLevel,
		heroLevelsGained = heroGained,
		heroLevel = heroNewLevel,
	}
end

function EconomyLogic.applyTrainingActivity(profile, heroId: string?, now: number)
	local dayId = Economy.getRiyadhDayId(now)
	if profile.training.dayId ~= dayId then
		profile.training.dayId = dayId
		profile.training.claims = 0
	end

	if profile.training.claims >= Economy.Rewards.trainingDailyCap.maxClaims then
		return { capped = true, claims = profile.training.claims }
	end

	profile.training.claims += 1
	local summary = EconomyLogic.grantProgress(profile, heroId, Economy.Rewards.trainingActivity)
	summary.capped = false
	summary.claims = profile.training.claims
	return summary
end

---------------------------------------------------------------------------
-- Daily & Weekly Missions (Asia/Riyadh 00:00 reset)
---------------------------------------------------------------------------

local function rollMissionsFromPool(pool, count: number, excludeIds, rngFn: ((number) -> number)?)
	local candidates = {}
	for _, def in pool do
		if not excludeIds or not excludeIds[def.id] then
			table.insert(candidates, def)
		end
	end

	local nextRand = rngFn or function(n: number)
		return math.random(1, n)
	end

	local picked = {}
	while #picked < count and #candidates > 0 do
		local idx = math.clamp(nextRand(#candidates), 1, #candidates)
		local def = table.remove(candidates, idx)
		table.insert(picked, {
			id = def.id,
			progress = 0,
			claimed = false,
		})
	end
	return picked
end

function EconomyLogic.refreshMissions(profile, now: number, rngFn: ((number) -> number)?): boolean
	local dayId = Economy.getRiyadhDayId(now)
	local weekId = Economy.getRiyadhWeekId(now)
	local changed = false

	if profile.missions.dayId ~= dayId or #profile.missions.daily ~= Economy.DAILY_COUNT then
		profile.missions.dayId = dayId
		profile.missions.rerollsUsed = 0
		profile.missions.daily = rollMissionsFromPool(Economy.DailyMissions, Economy.DAILY_COUNT, nil, rngFn)
		changed = true
	end

	if profile.missions.weekId ~= weekId or #profile.missions.weekly ~= Economy.WEEKLY_COUNT then
		profile.missions.weekId = weekId
		profile.missions.weekly = rollMissionsFromPool(Economy.WeeklyMissions, Economy.WEEKLY_COUNT, nil, rngFn)
		changed = true
	end

	return changed
end

function EconomyLogic.recordMissionEvent(profile, eventName: string, amount: number, now: number, rngFn: ((number) -> number)?)
	if type(amount) ~= "number" or amount <= 0 then
		return {}
	end
	EconomyLogic.refreshMissions(profile, now, rngFn)

	local add = math.floor(amount)
	if add <= 0 then
		return {}
	end

	local newlyCompleted = {}
	local function updateList(slotType: string, list)
		for index, item in list do
			local def = Economy.getMissionDef(slotType, item.id)
			if def and def.event == eventName and not item.claimed and item.progress < def.target then
				local prev = item.progress
				item.progress = math.min(def.target, prev + add)
				if prev < def.target and item.progress >= def.target then
					table.insert(newlyCompleted, {
						slotType = slotType,
						index = index,
						id = def.id,
						arabic = def.arabic,
					})
				end
			end
		end
	end

	updateList("daily", profile.missions.daily)
	updateList("weekly", profile.missions.weekly)
	return newlyCompleted
end

function EconomyLogic.claimMission(profile, slotType: string, index: number, now: number)
	EconomyLogic.refreshMissions(profile, now)
	local list = if slotType == "daily"
		then profile.missions.daily
		elseif slotType == "weekly" then profile.missions.weekly
		else nil
	if not list then
		return { ok = false, reason = "InvalidSlot", arabic = "نوع المهمة غير صحيح" }
	end

	local item = list[index]
	if not item then
		return { ok = false, reason = "InvalidIndex", arabic = "المهمة غير موجودة" }
	end
	local def = Economy.getMissionDef(slotType, item.id)
	if not def then
		return { ok = false, reason = "MissingDef", arabic = "تعريف المهمة غير موجود" }
	end
	if item.claimed then
		return { ok = false, reason = "AlreadyClaimed", arabic = "تم استلام المكافأة مسبقاً" }
	end
	if item.progress < def.target then
		return { ok = false, reason = "NotCompleted", arabic = "لم تكتمل المهمة بعد" }
	end

	item.claimed = true
	local progressResult = EconomyLogic.grantProgress(profile, nil, {
		coins = def.coins,
		gems = def.gems,
		accountXp = def.accountXp,
	})

	return {
		ok = true,
		reason = "Claimed",
		arabic = "تم استلام مكافأة المهمة",
		rewards = {
			coins = progressResult.coinsAdded,
			gems = progressResult.gemsAdded,
			accountXp = def.accountXp,
			accountLevelsGained = progressResult.accountLevelsGained,
			accountLevel = progressResult.accountLevel,
		},
	}
end

function EconomyLogic.rerollDailyMission(profile, index: number, now: number, rngFn: ((number) -> number)?)
	EconomyLogic.refreshMissions(profile, now, rngFn)
	if profile.missions.rerollsUsed >= Economy.DAILY_REROLLS then
		return { ok = false, reason = "NoRerollsLeft", arabic = "استنفدت التبديل اليومي" }
	end

	local item = profile.missions.daily[index]
	if not item then
		return { ok = false, reason = "InvalidIndex", arabic = "المهمة غير موجودة" }
	end
	if item.claimed then
		return { ok = false, reason = "AlreadyClaimed", arabic = "لا يمكن تبديل مهمة مستلمة" }
	end

	local exclude = {}
	for _, existing in profile.missions.daily do
		exclude[existing.id] = true
	end

	local replacement = rollMissionsFromPool(Economy.DailyMissions, 1, exclude, rngFn)
	if #replacement == 0 then
		return { ok = false, reason = "NoAlternative", arabic = "لا توجد مهمة بديلة متاحة" }
	end

	profile.missions.rerollsUsed += 1
	profile.missions.daily[index] = replacement[1]
	return {
		ok = true,
		reason = "Rerolled",
		arabic = "تم تبديل المهمة",
		mission = replacement[1],
	}
end

function EconomyLogic.buildMissionSnapshot(profile, now: number)
	EconomyLogic.refreshMissions(profile, now)

	local function buildList(slotType: string, list)
		local out = {}
		for index, item in list do
			local def = Economy.getMissionDef(slotType, item.id)
			if def then
				table.insert(out, {
					index = index,
					slotType = slotType,
					id = def.id,
					arabic = def.arabic,
					event = def.event,
					progress = item.progress,
					target = def.target,
					completed = item.progress >= def.target,
					claimed = item.claimed,
					coins = def.coins,
					gems = def.gems,
					accountXp = def.accountXp,
				})
			end
		end
		return out
	end

	return {
		dayId = profile.missions.dayId,
		weekId = profile.missions.weekId,
		rerollsLeft = math.max(0, Economy.DAILY_REROLLS - profile.missions.rerollsUsed),
		nextDailyReset = Economy.nextDailyResetAt(now),
		nextWeeklyReset = Economy.nextWeeklyResetAt(now),
		daily = buildList("daily", profile.missions.daily),
		weekly = buildList("weekly", profile.missions.weekly),
	}
end

return EconomyLogic
