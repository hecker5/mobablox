-- Server-authoritative currency transactions, hero shop purchases, and
-- idempotent MarketplaceService.ProcessReceipt handler.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared.Economy)
local EconomyRemotes = require(Shared.EconomyRemotes)

local DataService = require(script.Parent.DataService)
local EconomyLogic = require(script.Parent.EconomyLogic)

local EconomyService = {}

local BUY_DEBOUNCE = 0.3

local BuyHero = EconomyRemotes.getFunction("BuyHero")
local GetShopCatalog = EconomyRemotes.getFunction("GetShopCatalog")
local RewardNotice = EconomyRemotes.getEvent("RewardNotice")

local lastBuyAt = {}
local started = false

local function notifyReward(player: Player, payload)
	if player.Parent == Players then
		RewardNotice:FireClient(player, payload)
	end
end

function EconomyService.addCoins(player: Player, amount: number): boolean
	local profile = DataService.getProfile(player)
	if not profile then
		return false
	end
	local ok = EconomyLogic.addCurrency(profile, "coins", amount)
	if ok then
		DataService.markDirty(player)
		DataService.syncAttributes(player)
	end
	return ok
end

function EconomyService.addGems(player: Player, amount: number): boolean
	local profile = DataService.getProfile(player)
	if not profile then
		return false
	end
	local ok = EconomyLogic.addCurrency(profile, "gems", amount)
	if ok then
		DataService.markDirty(player)
		DataService.syncAttributes(player)
	end
	return ok
end

function EconomyService.spendCoins(player: Player, amount: number): boolean
	local profile = DataService.getProfile(player)
	if not profile then
		return false
	end
	local ok = EconomyLogic.spendCurrency(profile, "coins", amount)
	if ok then
		DataService.markDirty(player)
		DataService.syncAttributes(player)
	end
	return ok
end

function EconomyService.spendGems(player: Player, amount: number): boolean
	local profile = DataService.getProfile(player)
	if not profile then
		return false
	end
	local ok = EconomyLogic.spendCurrency(profile, "gems", amount)
	if ok then
		DataService.markDirty(player)
		DataService.syncAttributes(player)
	end
	return ok
end

function EconomyService.ownsHero(player: Player, heroId: string?): boolean
	if Economy.isFreeHero(heroId) then
		return true
	end
	local profile = DataService.getProfile(player)
	if not profile then
		return false
	end
	return EconomyLogic.ownsHero(profile, heroId)
end

function EconomyService.buyHero(player: Player, heroId: string)
	local profile = DataService.getProfile(player)
	if not profile then
		return { ok = false, reason = "ProfileNotLoaded", arabic = "جاري تحميل بياناتك، حاول بعد لحظة" }
	end

	local result = EconomyLogic.buyHero(profile, heroId)
	if result.ok then
		DataService.markDirty(player)
		DataService.syncAttributes(player)
		notifyReward(player, {
			kind = "HeroPurchased",
			heroId = heroId,
			arabic = result.arabic,
		})
		task.spawn(DataService.saveNow, player, false)
	end
	return result
end

local function handleProcessReceipt(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player or not DataService.isLoaded(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local profile = DataService.getProfile(player)
	if not profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local prevCoins = profile.coins
	local prevGems = profile.gems
	local prevOrderCount = #profile.receiptOrder
	local purchaseId = receiptInfo.PurchaseId

	local result = EconomyLogic.processReceipt(profile, receiptInfo, os.time())
	if result.status ~= "PurchaseGranted" then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if result.alreadyProcessed then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	-- Persist receipt before returning PurchaseGranted so a crash never loses a paid grant
	DataService.markDirty(player)
	local saved = DataService.saveNow(player, false)
	if not saved then
		profile.coins = prevCoins
		profile.gems = prevGems
		if type(purchaseId) == "string" then
			profile.processedReceipts[purchaseId] = nil
		end
		while #profile.receiptOrder > prevOrderCount do
			table.remove(profile.receiptOrder)
		end
		DataService.syncAttributes(player)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	DataService.syncAttributes(player)
	if result.product then
		notifyReward(player, {
			kind = "RobuxPurchase",
			arabic = result.product.arabic,
			coins = if result.product.currency == "coins" then result.product.amount else 0,
			gems = if result.product.currency == "gems" then result.product.amount else 0,
		})
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function EconomyService.start()
	if started then
		return
	end
	started = true

	MarketplaceService.ProcessReceipt = handleProcessReceipt

	BuyHero.OnServerInvoke = function(player: Player, heroId)
		if typeof(heroId) ~= "string" or #heroId > 32 then
			return { ok = false, reason = "InvalidInput", arabic = "طلب غير صالح" }
		end
		local now = os.clock()
		if lastBuyAt[player] and (now - lastBuyAt[player]) < BUY_DEBOUNCE then
			return { ok = false, reason = "RateLimited", arabic = "انتظر لحظة قبل المحاولة" }
		end
		lastBuyAt[player] = now
		return EconomyService.buyHero(player, heroId)
	end

	GetShopCatalog.OnServerInvoke = function(player: Player)
		local profile = DataService.getProfile(player)
		local heroesCatalog = {}
		for _, heroId in Economy.HeroOrder do
			local offer = Economy.getHeroOffer(heroId)
			if offer then
				table.insert(heroesCatalog, {
					id = offer.id,
					tier = offer.tier,
					price = offer.price,
					owned = if profile then EconomyLogic.ownsHero(profile, heroId) else Economy.isFreeHero(heroId),
				})
			end
		end
		return {
			heroes = heroesCatalog,
			devProducts = EconomyLogic.deepCopy(Economy.DevProducts),
		}
	end

	Players.PlayerRemoving:Connect(function(player)
		lastBuyAt[player] = nil
	end)
end

return EconomyService
