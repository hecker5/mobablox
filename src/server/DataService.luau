-- Player profile persistence using DataStoreService with session locking,
-- retries/backoff, autosave, BindToClose release, and Studio in-memory fallback.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared.Economy)
local EconomyLogic = require(script.Parent.EconomyLogic)

local DataService = {}

local DATASTORE_NAME = "KafuPlayerData_v1"
local MAX_LOAD_RETRIES = 4
local MAX_SAVE_RETRIES = 3

local JOB_ID = if game.JobId ~= "" then game.JobId else ("Studio-" .. HttpService:GenerateGUID(false))

local store = nil
local fallbackMode = false
local warnedFallback = false
local memoryStore = {}

local profiles = {} -- [Player] -> profile
local dirty = {} -- [Player] -> boolean
local saving = {} -- [Player] -> boolean (per-player UpdateAsync mutex)
local loadedCallbacks = {}
local started = false

local function enableFallback(reason: string)
	fallbackMode = true
	if not warnedFallback then
		warnedFallback = true
		warn("[KAFU DataService] DataStore unavailable (" .. reason .. "); using in-memory fallback for this session.")
	end
end

local function isStudioApiError(err: string): boolean
	if not RunService:IsStudio() then
		return false
	end
	local lower = string.lower(err)
	return string.find(lower, "studio", 1, true) ~= nil
		or string.find(lower, "api", 1, true) ~= nil
		or string.find(lower, "403", 1, true) ~= nil
		or string.find(lower, "publish", 1, true) ~= nil
end

local function keyFor(userId: number): string
	return "player_" .. tostring(userId)
end

local function initStore()
	if store or fallbackMode then
		return
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok and result then
		store = result
	else
		enableFallback(tostring(result))
	end
end

local function acquireLockSlot(player: Player)
	while saving[player] do
		task.wait(0.05)
	end
	saving[player] = true
end

local function releaseLockSlot(player: Player)
	saving[player] = nil
end

function DataService.syncAttributes(player: Player)
	local profile = profiles[player]
	if not profile or player.Parent ~= Players then
		return
	end

	player:SetAttribute("Coins", profile.coins)
	player:SetAttribute("Gems", profile.gems)
	player:SetAttribute("AccountLevel", profile.account.level)
	player:SetAttribute("AccountXP", profile.account.xp)
	player:SetAttribute("AccountXPMax", Economy.accountXpForLevel(profile.account.level))

	for _, heroId in Economy.HeroOrder do
		local entry = profile.heroes[heroId] or { level = 1, xp = 0 }
		player:SetAttribute("HeroLevel_" .. heroId, entry.level)
		player:SetAttribute("HeroXP_" .. heroId, entry.xp)
		player:SetAttribute("HeroXPMax_" .. heroId, Economy.heroXpForLevel(entry.level))
		player:SetAttribute("HeroOwned_" .. heroId, EconomyLogic.ownsHero(profile, heroId))
	end
end

function DataService.getProfile(player: Player?)
	if not player then
		return nil
	end
	return profiles[player]
end

function DataService.isLoaded(player: Player?): boolean
	return player ~= nil and profiles[player] ~= nil
end

function DataService.isFallbackMode(): boolean
	return fallbackMode
end

function DataService.markDirty(player: Player)
	if profiles[player] then
		dirty[player] = true
	end
end

function DataService.onProfileLoaded(callback: (Player, any) -> ())
	table.insert(loadedCallbacks, callback)
	for player, profile in profiles do
		task.spawn(callback, player, profile)
	end
end

function DataService.saveNow(player: Player, releaseLock: boolean?): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end

	acquireLockSlot(player)
	-- Re-read in case profile was cleared while waiting
	profile = profiles[player]
	if not profile then
		releaseLockSlot(player)
		return false
	end

	local key = keyFor(player.UserId)
	local now = os.time()

	if fallbackMode or not store then
		local ok, data = EconomyLogic.prepareSave(memoryStore[key], profile, JOB_ID, now, releaseLock)
		if ok and data then
			memoryStore[key] = data
			dirty[player] = false
		end
		releaseLockSlot(player)
		return ok
	end

	local lockLost = false
	for attempt = 1, MAX_SAVE_RETRIES do
		local writeOk = false
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(existing)
				local allowed, data = EconomyLogic.prepareSave(existing, profile, JOB_ID, os.time(), releaseLock)
				if not allowed then
					lockLost = true
					return nil
				end
				writeOk = true
				return data
			end)
		end)

		if lockLost then
			warn("[KAFU DataService] Save aborted for " .. player.Name .. ": session lock owned by another server.")
			releaseLockSlot(player)
			return false
		end

		if ok and writeOk then
			dirty[player] = false
			releaseLockSlot(player)
			return true
		end

		if not ok and isStudioApiError(tostring(err)) then
			enableFallback(tostring(err))
			local memOk, data = EconomyLogic.prepareSave(memoryStore[key], profile, JOB_ID, os.time(), releaseLock)
			if memOk and data then
				memoryStore[key] = data
				dirty[player] = false
			end
			releaseLockSlot(player)
			return memOk
		end

		if attempt < MAX_SAVE_RETRIES then
			task.wait(math.pow(2, attempt - 1))
		end
	end

	releaseLockSlot(player)
	return false
end

local function loadPlayer(player: Player)
	initStore()
	acquireLockSlot(player)

	local key = keyFor(player.UserId)
	local loadedProfile = nil
	local lockedByOther = false

	if fallbackMode or not store then
		local _, profile = EconomyLogic.tryAcquireLock(memoryStore[key], JOB_ID, os.time())
		loadedProfile = profile
		memoryStore[key] = EconomyLogic.deepCopy(profile)
	else
		for attempt = 1, MAX_LOAD_RETRIES do
			if player.Parent ~= Players then
				releaseLockSlot(player)
				return
			end

			lockedByOther = false
			local resultProfile = nil
			local stolenLock = false
			local prevJob: string? = nil

			local ok, err = pcall(function()
				store:UpdateAsync(key, function(existing)
					local allowed, profile, stolen, prev = EconomyLogic.tryAcquireLock(existing, JOB_ID, os.time())
					if not allowed then
						lockedByOther = true
						return nil
					end
					resultProfile = profile
					stolenLock = stolen
					prevJob = prev
					return profile
				end)
			end)

			if ok and resultProfile then
				loadedProfile = resultProfile
				if stolenLock then
					warn(
						string.format(
							"[KAFU DataService] Stole stale session lock for %s (previous job %s)",
							player.Name,
							tostring(prevJob)
						)
					)
				end
				break
			end

			if not ok and isStudioApiError(tostring(err)) then
				enableFallback(tostring(err))
				local _, profile = EconomyLogic.tryAcquireLock(memoryStore[key], JOB_ID, os.time())
				loadedProfile = profile
				memoryStore[key] = EconomyLogic.deepCopy(profile)
				break
			end

			if attempt < MAX_LOAD_RETRIES then
				task.wait(math.pow(2, attempt - 1))
			end
		end
	end

	releaseLockSlot(player)

	if player.Parent ~= Players then
		if loadedProfile then
			profiles[player] = loadedProfile
			DataService.saveNow(player, true)
			profiles[player] = nil
			dirty[player] = nil
		end
		return
	end

	if not loadedProfile then
		local msg = if lockedByOther
			then "حسابك مفتوح حالياً في سيرفر آخر، حاول بعد قليل."
			else "تعذّر تحميل بياناتك حالياً، حاول إعادة الدخول."
		player:Kick(msg)
		return
	end

	profiles[player] = loadedProfile
	dirty[player] = false
	DataService.syncAttributes(player)

	for _, callback in loadedCallbacks do
		task.spawn(callback, player, loadedProfile)
	end
end

local function onPlayerRemoving(player: Player)
	if profiles[player] then
		DataService.saveNow(player, true)
	end
	profiles[player] = nil
	dirty[player] = nil
end

function DataService.start()
	if started then
		return
	end
	started = true
	initStore()

	Players.PlayerAdded:Connect(function(player)
		task.spawn(loadPlayer, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end

	Players.PlayerRemoving:Connect(onPlayerRemoving)

	-- Periodic autosave & lock heartbeat
	task.spawn(function()
		while true do
			task.wait(Economy.AUTOSAVE_INTERVAL)
			for player in profiles do
				if player.Parent == Players then
					task.spawn(DataService.saveNow, player, false)
				end
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		local done = 0
		for player in profiles do
			pending += 1
			task.spawn(function()
				DataService.saveNow(player, true)
				done += 1
			end)
		end
		local deadline = os.clock() + 20
		while done < pending and os.clock() < deadline do
			task.wait(0.05)
		end
	end)
end

return DataService
