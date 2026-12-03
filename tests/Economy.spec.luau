-- Unit tests for Economy config and pure EconomyLogic (Lune-runnable).
-- Run with: lune run tests/Economy.spec.luau

local process = require("@lune/process")
local Economy = require("../src/shared/Economy")
local EconomyLogic = require("../src/server/EconomyLogic")

local passed, failed = 0, 0

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("  ✓ " .. name)
	else
		failed += 1
		print("  ✗ " .. name .. "\n      " .. tostring(err))
	end
end

local function equal(actual, expected, label: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function assertTrue(cond: boolean, label: string?)
	if not cond then
		error(label or "expected condition to be true", 2)
	end
end

print("Economy")

---------------------------------------------------------------------------
-- 1. Level curves & XP progression
---------------------------------------------------------------------------

test("account and hero XP curves scale linearly per level", function()
	equal(Economy.accountXpForLevel(1), 1000, "acc L1")
	equal(Economy.accountXpForLevel(2), 1250, "acc L2")
	equal(Economy.accountXpForLevel(5), 2000, "acc L5")

	equal(Economy.heroXpForLevel(1), 1000, "hero L1")
	equal(Economy.heroXpForLevel(2), 1200, "hero L2")
	equal(Economy.heroXpForLevel(5), 1800, "hero L5")
end)

test("applyXp handles multi-level jumps and 5th-level gem milestones", function()
	-- L1->2 (1000), L2->3 (1250), L3->4 (1500), L4->5 (1750) = 5500 total XP
	local lv, xp, xpMax, gained, coins, gems = Economy.applyXp(
		1,
		0,
		5600,
		Economy.MaxAccountLevel,
		Economy.accountXpForLevel,
		Economy.accountLevelReward
	)
	equal(lv, 5, "level")
	equal(xp, 100, "leftover xp")
	equal(xpMax, 2000, "L5 xpMax")
	equal(gained, 4, "levels gained")
	-- L2 (150) + L3 (150) + L4 (150) + L5 (500 coins, 25 gems) = 950 coins, 25 gems
	equal(coins, 950, "milestone coins")
	equal(gems, 25, "milestone gems")
end)

test("applyXp clamps at MaxHeroLevel and resets excess XP", function()
	local lv, xp, _, gained = Economy.applyXp(
		Economy.MaxHeroLevel - 1,
		0,
		999999,
		Economy.MaxHeroLevel,
		Economy.heroXpForLevel,
		Economy.heroLevelReward
	)
	equal(lv, Economy.MaxHeroLevel, "clamped level")
	equal(xp, 0, "clamped xp")
	equal(gained, 1, "only 1 level gained")

	local lv2, xp2, _, gained2, coins2, gems2 = Economy.applyXp(
		Economy.MaxHeroLevel,
		0,
		5000,
		Economy.MaxHeroLevel,
		Economy.heroXpForLevel,
		Economy.heroLevelReward
	)
	equal(lv2, Economy.MaxHeroLevel, "already max")
	equal(xp2, 0, "xp stays 0")
	equal(gained2, 0, "no extra levels")
	equal(coins2, 0, "no coins")
	equal(gems2, 0, "no gems")
end)

---------------------------------------------------------------------------
-- 2. Hero offers, ownership & shop purchases
---------------------------------------------------------------------------

test("hero catalog has 3 free, 5 medium (3000), and 4 high (6000) heroes", function()
	local freeCount, medCount, highCount = 0, 0, 0
	for _, heroId in Economy.HeroOrder do
		local offer = Economy.getHeroOffer(heroId)
		assertTrue(offer ~= nil, "offer exists for " .. heroId)
		if offer.tier == "Free" then
			equal(offer.price, 0, heroId .. " free price")
			freeCount += 1
		elseif offer.tier == "Medium" then
			equal(offer.price, 3000, heroId .. " med price")
			medCount += 1
		elseif offer.tier == "High" then
			equal(offer.price, 6000, heroId .. " high price")
			highCount += 1
		end
	end
	equal(freeCount, 3, "free count")
	equal(medCount, 5, "medium count")
	equal(highCount, 4, "high count")
	equal(Economy.isFreeHero("Tuwaiq"), true, "Tuwaiq free")
	equal(Economy.isFreeHero("Raad"), true, "Raad free")
	equal(Economy.isFreeHero("Siraj"), true, "Siraj free")
end)

test("buyHero validates coins, ownership, and invalid IDs", function()
	local profile = EconomyLogic.newProfile(1000)
	equal(EconomyLogic.ownsHero(profile, "Tuwaiq"), true, "starter owned")
	equal(EconomyLogic.ownsHero(profile, "Barq"), false, "Barq locked")

	local badHero = EconomyLogic.buyHero(profile, "NotAHero")
	equal(badHero.ok, false, "invalid rejected")
	equal(badHero.reason, "InvalidHero")

	local starterBuy = EconomyLogic.buyHero(profile, "Tuwaiq")
	equal(starterBuy.ok, false, "free hero already owned")
	equal(starterBuy.reason, "AlreadyOwned")

	EconomyLogic.addCurrency(profile, "coins", 2999)
	local broke = EconomyLogic.buyHero(profile, "Sarim")
	equal(broke.ok, false, "insufficient coins")
	equal(broke.reason, "InsufficientCoins")
	equal(profile.coins, 2999, "coins untouched")

	EconomyLogic.addCurrency(profile, "coins", 1)
	local bought = EconomyLogic.buyHero(profile, "Sarim")
	equal(bought.ok, true, "Sarim purchased")
	equal(profile.coins, 0, "coins deducted")
	equal(EconomyLogic.ownsHero(profile, "Sarim"), true, "Sarim now owned")

	EconomyLogic.addCurrency(profile, "coins", 5000)
	local dup = EconomyLogic.buyHero(profile, "Sarim")
	equal(dup.ok, false, "double buy blocked")
	equal(dup.reason, "AlreadyOwned")
	equal(profile.coins, 5000, "coins untouched on dup")
end)

---------------------------------------------------------------------------
-- 3. Idempotent Robux receipts & simulated DataStore failure rollback
---------------------------------------------------------------------------

test("processReceipt grants once and ignores duplicate PurchaseId", function()
	local profile = EconomyLogic.newProfile(1000)
	local mockLookup = function(productId: number)
		if productId == 9001 then
			return { id = "coins_small", productId = 9001, currency = "coins", amount = 1500, arabic = "كيس" }
		elseif productId == 9002 then
			return { id = "gems_small", productId = 9002, currency = "gems", amount = 100, arabic = "جواهر" }
		end
		return nil
	end

	local r1 = EconomyLogic.processReceipt(profile, { PurchaseId = "p-1", ProductId = 9001 }, 1000, mockLookup)
	equal(r1.status, "PurchaseGranted")
	equal(r1.alreadyProcessed, false)
	equal(profile.coins, 1500, "coins granted")

	-- Replay exact same PurchaseId -> PurchaseGranted without double grant
	local rDup = EconomyLogic.processReceipt(profile, { PurchaseId = "p-1", ProductId = 9001 }, 1005, mockLookup)
	equal(rDup.status, "PurchaseGranted")
	equal(rDup.alreadyProcessed, true)
	equal(profile.coins, 1500, "no double grant")

	local r2 = EconomyLogic.processReceipt(profile, { PurchaseId = "p-2", ProductId = 9002 }, 1010, mockLookup)
	equal(r2.status, "PurchaseGranted")
	equal(profile.gems, 100, "gems granted")

	-- Placeholder / unknown product IDs return NotProcessedYet
	equal(Economy.getDevProduct(0), nil, "placeholder ID 0 ignored")
	local rUnknown = EconomyLogic.processReceipt(profile, { PurchaseId = "p-3", ProductId = 0 }, 1020)
	equal(rUnknown.status, "NotProcessedYet")
	equal(rUnknown.reason, "UnknownProduct")

	-- Nil profile returns NotProcessedYet
	local rNoProf = EconomyLogic.processReceipt(nil, { PurchaseId = "p-4", ProductId = 9001 }, 1020, mockLookup)
	equal(rNoProf.status, "NotProcessedYet")
end)

test("processedReceipts evicts oldest IDs past MaxProcessedReceipts", function()
	local profile = EconomyLogic.newProfile(1000)
	local mockLookup = function()
		return { id = "gems_small", productId = 1, currency = "gems", amount = 10, arabic = "جواهر" }
	end
	for i = 1, Economy.MaxProcessedReceipts + 5 do
		EconomyLogic.processReceipt(profile, { PurchaseId = "tx-" .. tostring(i), ProductId = 1 }, 1000 + i, mockLookup)
	end
	equal(#profile.receiptOrder, Economy.MaxProcessedReceipts, "order bounded")
	equal(profile.processedReceipts["tx-1"], nil, "oldest evicted")
	assertTrue(profile.processedReceipts["tx-" .. tostring(Economy.MaxProcessedReceipts + 5)] ~= nil, "newest kept")
end)

test("simulated ProcessReceipt mock store rolls back on save failure", function()
	local profile = EconomyLogic.newProfile(1000)
	local mockLookup = function()
		return { id = "coins_small", productId = 9001, currency = "coins", amount = 1500, arabic = "كيس" }
	end
	local function mockHandleReceipt(loadedProfile, receiptInfo, saveSucceeds: boolean)
		if not loadedProfile then
			return "NotProcessedYet"
		end
		local prevCoins = loadedProfile.coins
		local prevGems = loadedProfile.gems
		local prevCount = #loadedProfile.receiptOrder
		local res = EconomyLogic.processReceipt(loadedProfile, receiptInfo, 1000, mockLookup)
		if res.status ~= "PurchaseGranted" then
			return "NotProcessedYet"
		end
		if res.alreadyProcessed then
			return "PurchaseGranted"
		end
		if not saveSucceeds then
			loadedProfile.coins = prevCoins
			loadedProfile.gems = prevGems
			loadedProfile.processedReceipts[receiptInfo.PurchaseId] = nil
			while #loadedProfile.receiptOrder > prevCount do
				table.remove(loadedProfile.receiptOrder)
			end
			return "NotProcessedYet"
		end
		return "PurchaseGranted"
	end

	equal(mockHandleReceipt(nil, { PurchaseId = "x1", ProductId = 9001 }, true), "NotProcessedYet", "unloaded")
	equal(mockHandleReceipt(profile, { PurchaseId = "x1", ProductId = 9001 }, false), "NotProcessedYet", "save failed")
	equal(profile.coins, 0, "rolled back coins")
	equal(profile.processedReceipts["x1"], nil, "rolled back receipt")
	equal(mockHandleReceipt(profile, { PurchaseId = "x1", ProductId = 9001 }, true), "PurchaseGranted", "retry succeeds")
	equal(profile.coins, 1500, "coins granted on retry")
end)

---------------------------------------------------------------------------
-- 4. Riyadh UTC+3 resets & mission lifecycle
---------------------------------------------------------------------------

test("Riyadh day and week boundaries flip exactly at 21:00:00 UTC (00:00 AST)", function()
	-- 1970-01-03 20:59:59 UTC = Saturday 23:59:59 Asia/Riyadh
	local beforeMidnight = 2 * 86400 + 20 * 3600 + 3599
	-- 1970-01-03 21:00:00 UTC = Sunday 00:00:00 Asia/Riyadh
	local atMidnight = beforeMidnight + 1

	equal(Economy.getRiyadhDayId(beforeMidnight), 2, "Saturday dayId")
	equal(Economy.getRiyadhDayId(atMidnight), 3, "Sunday dayId")
	equal(Economy.getRiyadhWeekId(beforeMidnight), 0, "Saturday weekId")
	equal(Economy.getRiyadhWeekId(atMidnight), 1, "Sunday weekId")
	equal(Economy.nextDailyResetAt(beforeMidnight), atMidnight, "next daily reset")
	equal(Economy.nextWeeklyResetAt(beforeMidnight), atMidnight, "next weekly reset")
end)

test("missions roll uniquely, track progress, claim once, and reroll 1/day", function()
	local tDay1 = 2 * 86400 + 20 * 3600 + 3599 -- Saturday 23:59:59 Riyadh
	local tDay2 = tDay1 + 1 -- Sunday 00:00:00 Riyadh

	local profile = EconomyLogic.newProfile(tDay1)
	local deterministicRng = function()
		return 1
	end
	EconomyLogic.refreshMissions(profile, tDay1, deterministicRng)

	equal(#profile.missions.daily, Economy.DAILY_COUNT, "3 daily missions")
	equal(#profile.missions.weekly, Economy.WEEKLY_COUNT, "3 weekly missions")

	-- Verify uniqueness
	local seen = {}
	for _, m in profile.missions.daily do
		assertTrue(not seen[m.id], "unique daily " .. m.id)
		seen[m.id] = true
	end

	-- Reroll daily slot 1 once
	local oldId = profile.missions.daily[1].id
	local r1 = EconomyLogic.rerollDailyMission(profile, 1, tDay1, deterministicRng)
	equal(r1.ok, true, "first reroll succeeds")
	assertTrue(profile.missions.daily[1].id ~= oldId, "mission replaced")

	local r2 = EconomyLogic.rerollDailyMission(profile, 2, tDay1, deterministicRng)
	equal(r2.ok, false, "second reroll same day blocked")
	equal(r2.reason, "NoRerollsLeft")

	-- Advance past midnight -> new day & new week resets rerolls
	local changed = EconomyLogic.refreshMissions(profile, tDay2, deterministicRng)
	equal(changed, true, "missions rolled on new day")
	equal(profile.missions.rerollsUsed, 0, "rerolls reset")

	-- Force slot 1 to a known mission (daily_play_2) and complete + claim it
	profile.missions.daily[1] = { id = "daily_play_2", progress = 0, claimed = false }
	local notReady = EconomyLogic.claimMission(profile, "daily", 1, tDay2)
	equal(notReady.ok, false, "cannot claim incomplete")
	equal(notReady.reason, "NotCompleted")

	EconomyLogic.recordMissionEvent(profile, "matchPlayed", 5, tDay2)
	equal(profile.missions.daily[1].progress, 2, "progress clamped at target 2")

	local claimOk = EconomyLogic.claimMission(profile, "daily", 1, tDay2)
	equal(claimOk.ok, true, "claim succeeds")
	equal(profile.coins, 150, "reward coins granted")
	equal(profile.account.xp, 250, "reward xp granted")

	local claimDup = EconomyLogic.claimMission(profile, "daily", 1, tDay2)
	equal(claimDup.ok, false, "double claim blocked")
	equal(claimDup.reason, "AlreadyClaimed")
end)

---------------------------------------------------------------------------
-- 5. Session lock acquisition, stealing, split-brain protection & migration
---------------------------------------------------------------------------

test("session lock blocks live servers, steals stale locks, and prevents split-brain", function()
	local existing = EconomyLogic.newProfile(1000)
	existing.coins = 777
	existing.sessionLock = { jobId = "server-A", lockedAt = 1000 }

	-- Live server conflict within timeout
	local okLive, _, stolenLive = EconomyLogic.tryAcquireLock(existing, "server-B", 1100, 180)
	equal(okLive, false, "live lock rejected")
	equal(stolenLive, false)

	-- Same server re-acquiring is allowed
	local okSame, sameProf, stolenSame = EconomyLogic.tryAcquireLock(existing, "server-A", 1100, 180)
	equal(okSame, true, "same job allowed")
	equal(stolenSame, false)
	equal(sameProf.coins, 777)

	-- Stale lock past timeout is stolen and preserves player coins
	local okStale, stolenProf, wasStolen, prevJob = EconomyLogic.tryAcquireLock(existing, "server-B", 1185, 180)
	equal(okStale, true, "stale lock stolen")
	equal(wasStolen, true)
	equal(prevJob, "server-A")
	equal(stolenProf.coins, 777, "data preserved on steal")
	equal(stolenProf.sessionLock.jobId, "server-B")

	-- prepareSave blocks server-A from overwriting server-B's stolen lock
	local saveOkA = EconomyLogic.prepareSave(stolenProf, existing, "server-A", 1190, true)
	equal(saveOkA, false, "split-brain overwrite blocked")

	-- server-B can save and release lock cleanly
	local saveOkB, releasedData = EconomyLogic.prepareSave(stolenProf, stolenProf, "server-B", 1195, true)
	equal(saveOkB, true, "owner save allowed")
	equal(releasedData.sessionLock, nil, "lock released")
end)

test("migrateProfile upgrades v0 payloads and backfills free heroes", function()
	local raw = { coins = 400, ownedHeroes = { Barq = true } }
	local migrated = EconomyLogic.migrateProfile(raw, 5000)
	equal(migrated.version, Economy.ProfileVersion)
	equal(migrated.coins, 400)
	equal(migrated.gems, 0)
	equal(migrated.ownedHeroes.Barq, true)
	equal(migrated.ownedHeroes.Tuwaiq, true)
	equal(migrated.ownedHeroes.Raad, true)
	equal(migrated.ownedHeroes.Siraj, true)
	equal(migrated.heroes.Reem.level, 1)
end)

---------------------------------------------------------------------------
-- 6. Training daily cap
---------------------------------------------------------------------------

test("training rewards cap daily and reset next Riyadh day", function()
	local day1 = 10000
	local day2 = Economy.nextDailyResetAt(day1)
	local profile = EconomyLogic.newProfile(day1)

	for i = 1, Economy.Rewards.trainingDailyCap.maxClaims do
		local res = EconomyLogic.applyTrainingActivity(profile, "Tuwaiq", day1)
		equal(res.capped, false, "claim " .. tostring(i))
	end
	equal(profile.coins, Economy.Rewards.trainingDailyCap.coins, "daily cap coins total")

	local capped = EconomyLogic.applyTrainingActivity(profile, "Tuwaiq", day1 + 60)
	equal(capped.capped, true, "capped after maxClaims")
	equal(profile.coins, Economy.Rewards.trainingDailyCap.coins, "no extra coins while capped")

	local nextDay = EconomyLogic.applyTrainingActivity(profile, "Tuwaiq", day2)
	equal(nextDay.capped, false, "reset next Riyadh day")
end)

print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then
	process.exit(1)
end
