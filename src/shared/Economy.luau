-- Shared economy, progression, hero pricing, and mission definitions (pure Luau, Lune-testable).

local Economy = {}

Economy.ProfileVersion = 1
Economy.StartingCoins = 0
Economy.StartingGems = 0
Economy.MaxProcessedReceipts = 200
Economy.MaxAccountLevel = 100
Economy.MaxHeroLevel = 50

Economy.RIYADH_OFFSET = 3 * 3600 -- UTC+3 (Asia/Riyadh, no DST)
Economy.DAILY_COUNT = 3
Economy.WEEKLY_COUNT = 3
Economy.DAILY_REROLLS = 1
Economy.LOCK_TIMEOUT = 180
Economy.AUTOSAVE_INTERVAL = 120

Economy.FreeHeroes = {
	Tuwaiq = true,
	Raad = true,
	Siraj = true,
}

Economy.HeroOrder = {
	"Tuwaiq",
	"Sarim",
	"Dirgham",
	"Sakhr",
	"Hassad",
	"Barq",
	"Raad",
	"Theeb",
	"Siraj",
	"Najma",
	"Ghaith",
	"Reem",
}

Economy.HeroOffers = {
	-- Free starter roster (one per role)
	Tuwaiq = {
		id = "Tuwaiq",
		tier = "Free",
		price = 0,
		reason = "Starter Tank: straightforward shield-and-spear frontline anchor.",
	},
	Raad = {
		id = "Raad",
		tier = "Free",
		price = 0,
		reason = "Starter Damage: accessible machine-gun and rocket kit for new players.",
	},
	Siraj = {
		id = "Siraj",
		tier = "Free",
		price = 0,
		reason = "Starter Support: clear lantern healing beam and burst AoE ultimate.",
	},

	-- Medium tier (3,000 coins)
	Sarim = {
		id = "Sarim",
		tier = "Medium",
		price = 3000,
		reason = "Dual-stance Sword/Shield Tank with rewarding stance-swap fundamentals.",
	},
	Sakhr = {
		id = "Sakhr",
		tier = "Medium",
		price = 3000,
		reason = "Brawler Tank focused on stone wall placement and zone control.",
	},
	Theeb = {
		id = "Theeb",
		tier = "Medium",
		price = 3000,
		reason = "Classic sniper Damage kit rewarding aim and trap positioning.",
	},
	Ghaith = {
		id = "Ghaith",
		tier = "Medium",
		price = 3000,
		reason = "Area-healing Support with lobbed splashes, rain cloud, and cleanse.",
	},
	Najma = {
		id = "Najma",
		tier = "Medium",
		price = 3000,
		reason = "Orb-tether Support balancing single-target healing and mobility.",
	},

	-- High tier (6,000 coins)
	Dirgham = {
		id = "Dirgham",
		tier = "High",
		price = 6000,
		reason = "High-impact dive Tank with targeted pounce, dome shield, and giant rage.",
	},
	Barq = {
		id = "Barq",
		tier = "High",
		price = 6000,
		reason = "High-skill hyper-mobile assassin Damage with parry and dash resets.",
	},
	Hassad = {
		id = "Hassad",
		tier = "High",
		price = 6000,
		reason = "Aggressive lifesteal/poison Damage with hook combos and reset executes.",
	},
	Reem = {
		id = "Reem",
		tier = "High",
		price = 6000,
		reason = "Tactical precision Support with death-prevention arrow and team Rally ult.",
	},
}

function Economy.getHeroOffer(heroId: string?)
	if type(heroId) ~= "string" then
		return nil
	end
	return Economy.HeroOffers[heroId]
end

function Economy.isFreeHero(heroId: string?): boolean
	return type(heroId) == "string" and Economy.FreeHeroes[heroId] == true
end

function Economy.getHeroPrice(heroId: string?): number?
	local offer = Economy.getHeroOffer(heroId)
	return if offer then offer.price else nil
end

Economy.Rewards = {
	matchWin = { coins = 120, accountXp = 300, heroXp = 250 },
	matchLoss = { coins = 60, accountXp = 150, heroXp = 125 },
	matchPlayed = { coins = 30, accountXp = 100, heroXp = 80 },
	kill = { coins = 10, accountXp = 35, heroXp = 40 },
	assist = { coins = 6, accountXp = 20, heroXp = 25 },
	healPer1000 = { coins = 4, accountXp = 15, heroXp = 20 },
	objectivePer10s = { coins = 5, accountXp = 18, heroXp = 20 },
	trainingActivity = { coins = 15, accountXp = 40, heroXp = 45 },
	trainingDailyCap = { maxClaims = 10, coins = 150, accountXp = 400, heroXp = 450 },
}

function Economy.accountXpForLevel(level: number): number
	return 1000 + (math.max(1, math.floor(level)) - 1) * 250
end

function Economy.heroXpForLevel(level: number): number
	return 1000 + (math.max(1, math.floor(level)) - 1) * 200
end

function Economy.accountLevelReward(newLevel: number)
	local lv = math.floor(newLevel)
	return {
		coins = if lv % 5 == 0 then 500 else 150,
		gems = if lv % 5 == 0 then 25 else 0,
	}
end

function Economy.heroLevelReward(newLevel: number)
	local lv = math.floor(newLevel)
	return {
		coins = if lv % 5 == 0 then 300 else 100,
		gems = if lv % 5 == 0 then 15 else 0,
	}
end

-- Applies XP to a level/xp pair, advancing across multiple levels if needed.
-- Returns: newLevel, newXp, xpMax, levelsGained, rewardCoins, rewardGems
function Economy.applyXp(
	level: number,
	xp: number,
	addedXp: number,
	maxLevel: number,
	xpCurveFn: (number) -> number,
	rewardFn: ((number) -> { coins: number, gems: number })?
): (number, number, number, number, number, number)
	local curLevel = math.clamp(math.floor(level), 1, maxLevel)
	local curXp = math.max(0, math.floor(xp))
	local gain = math.max(0, math.floor(addedXp))

	if curLevel >= maxLevel then
		return maxLevel, 0, xpCurveFn(maxLevel), 0, 0, 0
	end

	curXp += gain
	local levelsGained = 0
	local rewardCoins = 0
	local rewardGems = 0

	while curLevel < maxLevel do
		local needed = xpCurveFn(curLevel)
		if curXp < needed then
			break
		end
		curXp -= needed
		curLevel += 1
		levelsGained += 1
		if rewardFn then
			local reward = rewardFn(curLevel)
			rewardCoins += reward.coins or 0
			rewardGems += reward.gems or 0
		end
	end

	if curLevel >= maxLevel then
		curLevel = maxLevel
		curXp = 0
	end

	return curLevel, curXp, xpCurveFn(curLevel), levelsGained, rewardCoins, rewardGems
end

function Economy.getRiyadhDayId(unixTime: number): number
	return math.floor((unixTime + Economy.RIYADH_OFFSET) / 86400)
end

-- Unix epoch (1970-01-01) was Thursday (+4 offset aligns week boundaries to Sunday 00:00 Asia/Riyadh)
function Economy.getRiyadhWeekId(unixTime: number): number
	return math.floor((Economy.getRiyadhDayId(unixTime) + 4) / 7)
end

function Economy.nextDailyResetAt(unixTime: number): number
	return (Economy.getRiyadhDayId(unixTime) + 1) * 86400 - Economy.RIYADH_OFFSET
end

function Economy.nextWeeklyResetAt(unixTime: number): number
	return ((Economy.getRiyadhWeekId(unixTime) + 1) * 7 - 4) * 86400 - Economy.RIYADH_OFFSET
end

Economy.DailyMissions = {
	{
		id = "daily_play_2",
		arabic = "العب مباراتين",
		event = "matchPlayed",
		target = 2,
		coins = 150,
		gems = 0,
		accountXp = 250,
	},
	{
		id = "daily_win_1",
		arabic = "فُز بمباراة واحدة",
		event = "matchWin",
		target = 1,
		coins = 220,
		gems = 5,
		accountXp = 350,
	},
	{
		id = "daily_kills_10",
		arabic = "حقق 10 تصفيات",
		event = "kill",
		target = 10,
		coins = 180,
		gems = 0,
		accountXp = 300,
	},
	{
		id = "daily_kills_20",
		arabic = "حقق 20 تصفية",
		event = "kill",
		target = 20,
		coins = 280,
		gems = 5,
		accountXp = 450,
	},
	{
		id = "daily_assists_8",
		arabic = "ساعد فريقك بـ 8 تمريرات حاسمة",
		event = "assist",
		target = 8,
		coins = 160,
		gems = 0,
		accountXp = 250,
	},
	{
		id = "daily_heal_5k",
		arabic = "اشفِ الحلفاء بمقدار 5,000 صحة",
		event = "heal",
		target = 5000,
		coins = 200,
		gems = 0,
		accountXp = 300,
	},
	{
		id = "daily_obj_45s",
		arabic = "امسك نقطة الديرة 45 ثانية",
		event = "objectiveTime",
		target = 45,
		coins = 200,
		gems = 0,
		accountXp = 320,
	},
	{
		id = "daily_train_3",
		arabic = "أكمل 3 تمارين في ساحة التدريب",
		event = "trainingActivity",
		target = 3,
		coins = 120,
		gems = 0,
		accountXp = 180,
	},
}

Economy.WeeklyMissions = {
	{
		id = "weekly_play_10",
		arabic = "العب 10 مباريات هذا الأسبوع",
		event = "matchPlayed",
		target = 10,
		coins = 650,
		gems = 15,
		accountXp = 1200,
	},
	{
		id = "weekly_win_5",
		arabic = "فُز بـ 5 مباريات هذا الأسبوع",
		event = "matchWin",
		target = 5,
		coins = 900,
		gems = 25,
		accountXp = 1600,
	},
	{
		id = "weekly_kills_60",
		arabic = "حقق 60 تصفية في المباريات",
		event = "kill",
		target = 60,
		coins = 750,
		gems = 20,
		accountXp = 1400,
	},
	{
		id = "weekly_assists_35",
		arabic = "ساهم بـ 35 مساعدة للفريق",
		event = "assist",
		target = 35,
		coins = 650,
		gems = 15,
		accountXp = 1200,
	},
	{
		id = "weekly_heal_25k",
		arabic = "قدّم 25,000 شفاء للحلفاء",
		event = "heal",
		target = 25000,
		coins = 750,
		gems = 20,
		accountXp = 1400,
	},
	{
		id = "weekly_obj_240s",
		arabic = "سيطر على الديرة 240 ثانية",
		event = "objectiveTime",
		target = 240,
		coins = 800,
		gems = 20,
		accountXp = 1500,
	},
}

function Economy.getMissionDef(slotType: string, id: string)
	local pool = if slotType == "daily" then Economy.DailyMissions elseif slotType == "weekly" then Economy.WeeklyMissions else nil
	if not pool then
		return nil
	end
	for _, def in pool do
		if def.id == id then
			return def
		end
	end
	return nil
end

-- Developer Product placeholders (replace productId = 0 with live Roblox DevProduct IDs once created)
Economy.DevProducts = {
	{
		id = "coins_small",
		productId = 0,
		placeholder = true,
		currency = "coins",
		amount = 1500,
		arabic = "كيس عملات صغير (1,500)",
		robuxHint = 79,
	},
	{
		id = "coins_medium",
		productId = 0,
		placeholder = true,
		currency = "coins",
		amount = 4000,
		arabic = "صندوق عملات متوسط (4,000)",
		robuxHint = 199,
	},
	{
		id = "coins_large",
		productId = 0,
		placeholder = true,
		currency = "coins",
		amount = 10000,
		arabic = "خزينة عملات كبيرة (10,000)",
		robuxHint = 449,
	},
	{
		id = "gems_small",
		productId = 0,
		placeholder = true,
		currency = "gems",
		amount = 100,
		arabic = "حزمة جواهر صغيرة (100)",
		robuxHint = 99,
	},
	{
		id = "gems_medium",
		productId = 0,
		placeholder = true,
		currency = "gems",
		amount = 350,
		arabic = "حزمة جواهر متوسطة (350)",
		robuxHint = 299,
	},
	{
		id = "gems_large",
		productId = 0,
		placeholder = true,
		currency = "gems",
		amount = 900,
		arabic = "خزينة جواهر فاخرة (900)",
		robuxHint = 699,
	},
}

function Economy.getDevProduct(productId: number?)
	if type(productId) ~= "number" or productId <= 0 then
		return nil
	end
	for _, product in Economy.DevProducts do
		if product.productId == productId then
			return product
		end
	end
	return nil
end

return Economy
