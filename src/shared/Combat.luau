-- Pure combat math. No Roblox APIs here, so it can be unit-tested with Lune.

local Combat = {}

-- Linear damage falloff between startDist and endDist, down to minMult.
function Combat.falloff(damage: number, distance: number, startDist: number?, endDist: number?, minMult: number?)
	if not startDist or not endDist or distance <= startDist then
		return damage
	end
	local floor = minMult or 0.5
	if distance >= endDist then
		return damage * floor
	end
	local t = (distance - startDist) / (endDist - startDist)
	return damage * (1 - t * (1 - floor))
end

-- Applies damage to health + overshield.
-- mods = { invulnerable: boolean?, damageReduction: number? (0..1), damageTakenMult: number? }
-- Returns newHealth, newOvershield, healthLost, overshieldLost
function Combat.computeDamage(health: number, overshield: number, amount: number, mods)
	mods = mods or {}
	if mods.invulnerable or amount <= 0 or health <= 0 then
		return health, overshield, 0, 0
	end
	local reduction = math.clamp(mods.damageReduction or 0, 0, 0.95)
	local final = amount * (mods.damageTakenMult or 1) * (1 - reduction)
	local absorbed = math.min(overshield, final)
	local rest = final - absorbed
	local lost = math.min(health, rest)
	return health - lost, overshield - absorbed, lost, absorbed
end

-- Returns newHealth, healed
function Combat.computeHeal(health: number, maxHealth: number, amount: number)
	if health <= 0 or amount <= 0 then
		return health, 0
	end
	local healed = math.max(0, math.min(maxHealth - health, amount))
	return health + healed, healed
end

-- Ult charge in percent (0..100). points = damage + healing (+ passive).
function Combat.addUlt(current: number, points: number, cost: number)
	if cost <= 0 then
		return 100
	end
	return math.clamp(current + points / cost * 100, 0, 100)
end

-- Interpolated multiplier for a charged (scoped) shot.
function Combat.chargeMult(elapsed: number, chargeTime: number, minMult: number, maxMult: number)
	if chargeTime <= 0 then
		return maxMult
	end
	local t = math.clamp(elapsed / chargeTime, 0, 1)
	return minMult + (maxMult - minMult) * t
end

-- Time between shots of a gun that spins up (Raad): from spin.from to spin.to
-- over spin.time seconds of continuous fire.
function Combat.spinCooldown(spin, elapsed: number): number
	local t = math.clamp(elapsed / spin.time, 0, 1)
	return spin.from + (spin.to - spin.from) * t
end

-- Control point state
function Combat.newCaptureState(teamA: string, teamB: string)
	return {
		owner = nil, -- team that owns the point
		capturingTeam = nil, -- team currently building capture progress
		progress = 0, -- 0..100 capture progress of capturingTeam
		contested = false,
		scores = { [teamA] = 0, [teamB] = 0 },
	}
end

-- Advances control point state by dt seconds.
-- counts = { [teamName] = number of living players on the point }
-- rules = { teams = {teamA, teamB}, captureTime = seconds, scoreRate = percent per second }
function Combat.stepCapture(state, counts, dt: number, rules)
	local teamA, teamB = rules.teams[1], rules.teams[2]
	local countA, countB = counts[teamA] or 0, counts[teamB] or 0
	state.contested = countA > 0 and countB > 0

	local present = nil
	if countA > 0 and countB == 0 then
		present = teamA
	elseif countB > 0 and countA == 0 then
		present = teamB
	end

	-- The owner scores while holding the point. Like overtime, the owner
	-- cannot finish the round while enemies stand on the point.
	if state.owner then
		local score = state.scores[state.owner]
		local cap = 100
		if state.contested or (present ~= nil and present ~= state.owner) then
			cap = 99
		end
		state.scores[state.owner] = math.max(score, math.min(score + rules.scoreRate * dt, cap))
	end

	if state.contested then
		return state
	end

	local rate = dt / rules.captureTime * 100

	if present and present ~= state.owner then
		if state.capturingTeam and state.capturingTeam ~= present and state.progress > 0 then
			-- Undo the other team's progress first
			state.progress = math.max(0, state.progress - rate)
			if state.progress == 0 then
				state.capturingTeam = present
			end
			return state
		end
		state.capturingTeam = present
		state.progress += rate
		if state.progress >= 100 then
			state.owner = present
			state.progress = 0
			state.capturingTeam = nil
		end
	elseif state.progress > 0 then
		-- Nobody capturing (empty point or owner on it): progress decays
		local decay = if present == nil then rate * 0.5 else rate
		state.progress = math.max(0, state.progress - decay)
		if state.progress == 0 then
			state.capturingTeam = nil
		end
	end

	return state
end

function Combat.winner(state)
	for team, score in state.scores do
		if score >= 100 then
			return team
		end
	end
	return nil
end

-- Used for the "الكفو" (MVP) title at the end of a round.
function Combat.mvpScore(stats)
	return (stats.kills or 0) * 3000 + (stats.damage or 0) + (stats.heal or 0) - (stats.deaths or 0) * 1000
end

return Combat
