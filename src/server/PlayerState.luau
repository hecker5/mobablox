-- Per-player server state. Shared by all server services.

local PlayerState = {}

local states = {}

function PlayerState.create(player: Player)
	local state = {
		player = player,
		heroId = nil,
		hero = nil,
		lifeId = 0, -- increases on every spawn, used to cancel stale delayed actions
		ult = 0,
		mode = nil,
		cooldowns = {},
		charges = {},
		chargeTimers = {},
		holding = {},
		ammo = nil,
		reloading = false,
		combo = 0,
		lastMelee = 0,
		scopeStart = nil,
		fireRateMult = 1,
		fireRateUntil = 0,
		-- Shield (Tuwaiq / Sarim)
		barrier = nil,
		shieldHealth = nil,
		shieldLastDamage = 0,
		shieldBrokenUntil = 0,
		-- Beam (Siraj)
		beam = nil,
		-- Orb (Najma)
		orb = nil,
		orbTarget = nil,
		deployables = {},
		stats = { kills = 0, deaths = 0, damage = 0, heal = 0 },
	}
	states[player] = state
	return state
end

function PlayerState.get(player: Player?)
	if player == nil then
		return nil
	end
	return states[player]
end

function PlayerState.remove(player: Player)
	states[player] = nil
end

function PlayerState.all()
	return states
end

function PlayerState.resetStats(state)
	state.stats = { kills = 0, deaths = 0, damage = 0, heal = 0 }
end

return PlayerState
