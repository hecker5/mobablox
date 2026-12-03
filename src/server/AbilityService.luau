-- Runs every hero ability on the server. Abilities are data-driven: each hero
-- definition says which generic ability "type" a slot uses, plus its numbers.
-- Movement (dash, leap, hover, glide) is applied by the client for
-- responsiveness; the server validates cooldowns and handles the damage.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Combat)
local Config = require(Shared.Config)
local Heroes = require(Shared.Heroes)
local Remotes = require(Shared.Remotes)
local SwingStyles = require(Shared.SwingStyles)
local WeaponModels = require(Shared.WeaponModels)

local Barriers = require(script.Parent.Barriers)
local CombatService = require(script.Parent.CombatService)
local MeleeSweep = require(script.Parent.MeleeSweep)
local PlayerState = require(script.Parent.PlayerState)
local Projectiles = require(script.Parent.Projectiles)
local StatusService = require(script.Parent.StatusService)

local AbilityService = {}

local UseAbility = Remotes.get("UseAbility")
local AbilityState = Remotes.get("AbilityState")

local now = CombatService.now

local VALID_SLOTS = {
	Primary = true,
	Secondary = true,
	Mobility = true,
	Ability = true,
	Ultimate = true,
	Reload = true,
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function getAbility(state, slot)
	return Heroes.getAbility(state.hero, slot, state.mode)
end

local function teamColor(team: string?): Color3
	local info = Config.getTeam(team)
	return if info then info.color else Color3.new(1, 1, 1)
end

local function sendState(state, slot: string)
	local def = getAbility(state, slot)
	if not def then
		return
	end
	local readyAt = state.cooldowns[slot] or 0
	if def.charges then
		readyAt = state.chargeTimers[slot] or 0
	end
	AbilityState:FireClient(state.player, {
		slot = slot,
		readyAt = readyAt,
		charges = if def.charges then (state.charges[slot] or def.charges) else nil,
		maxCharges = def.charges,
	})
end

function AbilityService.sendAll(state)
	for _, slot in Heroes.Slots do
		sendState(state, slot)
	end
end

local function rechargeCharges(state, slot: string, def): boolean
	local timer = state.chargeTimers[slot]
	local changed = false
	if state.charges[slot] == nil then
		state.charges[slot] = def.charges
	end
	while timer and now() >= timer and state.charges[slot] < def.charges do
		state.charges[slot] += 1
		changed = true
		if state.charges[slot] < def.charges then
			timer += def.cooldown
		else
			timer = nil
		end
	end
	state.chargeTimers[slot] = timer
	return changed
end

local function isReady(state, slot: string, def): boolean
	if def.charges then
		rechargeCharges(state, slot, def)
		return state.charges[slot] > 0
	end
	return now() + Config.FireTolerance >= (state.cooldowns[slot] or 0)
end

local function primaryCooldown(state, def): number
	local cooldown = def.cooldown or 0
	if def.spinUp then
		-- Heavy guns start slow and reach full speed while the trigger is held
		local t = now()
		if t - (state.lastShot or 0) > def.spinUp.reset then
			state.spinStart = t
		end
		state.lastShot = t
		local braced = t < (state.braceUntil or 0)
		cooldown = if braced then def.spinUp.to else Combat.spinCooldown(def.spinUp, t - (state.spinStart or t))
	end
	if now() < state.fireRateUntil then
		cooldown /= state.fireRateMult
	end
	return cooldown
end

local function consume(state, slot: string, def)
	if def.charges then
		state.charges[slot] -= 1
		if state.chargeTimers[slot] == nil then
			state.chargeTimers[slot] = now() + def.cooldown
		end
	else
		local cooldown = if slot == "Primary" or slot == "Secondary" then primaryCooldown(state, def) else def.cooldown
		if def.rageCooldown and now() < (state.rageUntil or 0) then
			cooldown = def.rageCooldown
		end
		state.cooldowns[slot] = now() + (cooldown or 0)
	end
	-- Very frequent abilities (guns) don't need a UI update every shot
	if (def.cooldown or 0) >= 1 or def.charges then
		sendState(state, slot)
	end
end

-- Spreads a direction randomly inside a cone of the given angle (degrees).
local function applySpread(direction: Vector3, degrees: number): Vector3
	if degrees <= 0 then
		return direction
	end
	local frame = CFrame.lookAt(Vector3.zero, direction)
	local tilt = math.rad(degrees) * math.sqrt(math.random())
	local around = math.random() * math.pi * 2
	return (frame * CFrame.Angles(0, 0, around) * CFrame.Angles(tilt, 0, 0)).LookVector
end

local function makeContext(state, origin, direction)
	local character = state.player.Character
	local root = CombatService.getRoot(character)
	local head = character:FindFirstChild("Head") or root

	local dir = root.CFrame.LookVector
	if typeof(direction) == "Vector3" and direction.Magnitude > 0.01 and direction.Magnitude < 1e4 then
		dir = direction.Unit
	end
	local cameraOrigin = head.Position
	if typeof(origin) == "Vector3" and (origin - head.Position).Magnitude <= Config.AimOriginTolerance then
		cameraOrigin = origin
	end
	-- Start shots at the point of the camera ray closest to the head, so walls
	-- behind the character (between it and the camera) never block shots.
	local along = math.max(0, (head.Position - cameraOrigin):Dot(dir))
	local shotStart = cameraOrigin + dir * along

	local tool = character:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")

	return {
		state = state,
		lifeId = state.lifeId, -- the life this ability was used in
		player = state.player,
		hero = state.hero,
		char = character,
		root = root,
		head = head,
		team = CombatService.teamOfPlayer(state.player),
		dir = dir,
		shotStart = shotStart,
		muzzle = if handle then handle.Position else head.Position,
	}
end

-- Where the crosshair is pointing in the world (first hit along the camera ray).
local function aimPoint(ctx, range: number): Vector3
	local hit = CombatService.raycast(ctx.shotStart, ctx.dir * range, ctx.team, { ctx.char })
	return if hit then hit.position else ctx.shotStart + ctx.dir * range
end

local function directionFrom(ctx, from: Vector3, range: number): Vector3
	local offset = aimPoint(ctx, range) - from
	if offset.Magnitude < 0.5 then
		return ctx.dir
	end
	return offset.Unit
end

-- The floor under a point. Units and barriers in the way are skipped, so a
-- deployable aimed at an enemy's body lands at the enemy's feet.
local function groundBelow(position: Vector3, ctx): Vector3?
	local ignore = { ctx.char }
	for _ = 1, 4 do
		local hit = CombatService.raycast(position, Vector3.new(0, -60, 0), ctx.team, ignore, true)
		if not hit then
			return nil
		end
		if hit.kind == "world" then
			return hit.position
		end
		table.insert(ignore, hit.model or hit.part)
	end
	return nil
end

-- Lets a slot be pressed again while something it made is still alive
-- (Sakhr's wall detonation, ending Raad's brace early).
local function setRecast(state, slot: string, callback)
	state.recast[slot] = callback
	state.player:SetAttribute("Recast" .. slot, callback ~= nil)
end

local function isGrounded(ctx): boolean
	-- Hero models are taller than the default avatar (HipHeight ~3.1), so the
	-- ray must reach past the hips or landing is never detected.
	local humanoid = ctx.char:FindFirstChildOfClass("Humanoid")
	local reach = ctx.root.Size.Y / 2 + (if humanoid then humanoid.HipHeight else 2) + 1
	local hit = CombatService.raycast(ctx.root.Position, Vector3.new(0, -reach, 0), ctx.team, { ctx.char }, true)
	return hit ~= nil
end

local function flatLook(root: BasePart): Vector3
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
end

---------------------------------------------------------------------------
-- Shields (Tuwaiq's shield and Sarim's shield mode)
---------------------------------------------------------------------------

local function lowerShield(state)
	if state.barrier then
		Barriers.remove(state.barrier)
		state.barrier = nil
	end
	local character = state.player.Character
	if character then
		StatusService.setSpeedMod(character, "Shield", nil)
	end
	state.player:SetAttribute("ShieldUp", false)
end

local function raiseShield(state, def, slot: string): boolean
	if state.barrier then
		return true
	end
	if now() < state.shieldBrokenUntil then
		return false
	end
	state.shieldHealth = state.shieldHealth or def.health
	if state.shieldHealth < def.health * 0.1 then
		return false
	end
	local character = state.player.Character
	local team = CombatService.teamOfPlayer(state.player)
	state.barrier = Barriers.create({
		owner = character,
		team = team,
		size = def.size,
		distance = def.distance,
		color = teamColor(team),
		health = state.shieldHealth,
		maxHealth = def.health,
		onDamage = function(barrier, blocked)
			-- Tuwaiq: part of what the shield blocks powers his next charge
			if def.storeBlocked and blocked > 0 then
				state.storedDamage = math.min(def.storeBlocked.max, (state.storedDamage or 0) + blocked * def.storeBlocked.ratio)
				state.player:SetAttribute("StoredDamage", math.floor(state.storedDamage))
			end
			state.shieldHealth = barrier.health
			state.shieldLastDamage = now()
			state.player:SetAttribute("ShieldHealth", math.floor(barrier.health))
		end,
		onBreak = function()
			state.barrier = nil
			state.shieldHealth = 0
			state.shieldBrokenUntil = now() + def.breakCooldown
			state.cooldowns[slot] = state.shieldBrokenUntil
			lowerShield(state)
			if state.hero and state.hero.defaultMode and state.mode ~= state.hero.defaultMode then
				state.mode = state.hero.defaultMode
				state.player:SetAttribute("Mode", state.mode)
				WeaponModels.setForm(character:FindFirstChildOfClass("Tool"), state.mode)
				CombatService.effect("AnimHold", { model = character, style = "Brace", on = false })
				for _, heroSlot in Heroes.Slots do
					sendState(state, heroSlot)
				end
			end
			sendState(state, slot)
			if character.Parent then
				CombatService.effect("ShieldBreak", { model = character })
			end
		end,
	})
	if not state.barrier then
		return false
	end
	StatusService.setSpeedMod(character, "Shield", def.speedMult)
	state.player:SetAttribute("ShieldUp", true)
	return true
end

local function shieldDefinition(state)
	local secondary = state.hero and state.hero.abilities.Secondary
	if not secondary then
		return nil
	end
	if secondary.type == "Shield" then
		return secondary
	elseif secondary.type == "ModeSwitch" then
		return secondary.shield
	end
	return nil
end

---------------------------------------------------------------------------
-- Orb (Najma)
---------------------------------------------------------------------------

-- Orbs that fly to an ally and heal it (Najma's guiding orb and her ultimate)
local function makeOrbPart(state, name: string): BasePart
	local orb = Instance.new("Part")
	orb.Name = name
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.new(1.6, 1.6, 1.6)
	orb.Material = Enum.Material.Neon
	orb.Color = state.hero.color
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanQuery = false
	orb.CanTouch = false
	orb.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = state.hero.color
	light.Range = 10
	light.Brightness = 2
	light.Parent = orb
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new(state.hero.color)
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new(0.25, 0)
	sparkle.Lifetime = NumberRange.new(0.4, 0.8)
	sparkle.Rate = 20
	sparkle.Speed = NumberRange.new(0.5, 1.5)
	sparkle.Parent = orb
	orb:SetAttribute("Owner", state.player.Name)
	return orb
end

local function createOrb(state)
	local orb = makeOrbPart(state, "NajmaOrb")
	local root = CombatService.getRoot(state.player.Character)
	if root then
		orb.CFrame = root.CFrame * CFrame.new(1.8, 2.2, 0.5)
	end
	orb.Parent = CombatService.effectsFolder
	state.orb = orb
	state.orbTarget = nil
end

local function updateOrb(state, dt: number)
	local orb = state.orb
	local character = state.player.Character
	local root = CombatService.getRoot(character)
	if not orb or not root then
		return
	end
	local def = state.hero.abilities.Primary
	local target = state.orbTarget
	if target and target ~= character then
		local targetRoot = CombatService.getRoot(target)
		if not CombatService.isAlive(target) or not targetRoot or (targetRoot.Position - root.Position).Magnitude > def.leash then
			state.orbTarget = nil
			target = nil
			state.player:SetAttribute("OrbTarget", "")
		end
	end
	local goal
	local bob = math.sin(os.clock() * 3) * 0.3
	if target then
		local targetRoot = CombatService.getRoot(target)
		goal = targetRoot.Position + Vector3.new(0, 4 + bob, 0)
	else
		goal = (root.CFrame * CFrame.new(1.8, 2.2 + bob, 0.5)).Position
	end
	local alpha = math.clamp(dt * 10, 0, 1)
	orb.CFrame = CFrame.new(orb.Position:Lerp(goal, alpha))
end

---------------------------------------------------------------------------
-- Deployables (Siraj's lantern, Theeb's trap)
---------------------------------------------------------------------------

local function newPart(props)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	for key, value in props do
		part[key] = value
	end
	return part
end

-- Dome (Dirgham) and rock wall (Sakhr): barriers that stand in the world for a while
local function createBarrierDeployable(ctx, def, ground: Vector3)
	local deployable = { alive = true }
	local barrier
	if def.kind == "Dome" then
		barrier = Barriers.createStatic({
			team = ctx.team,
			cframe = CFrame.new(ground),
			size = Vector3.one * def.radius * 2,
			shape = "Ball",
			color = teamColor(ctx.team),
			health = def.health,
			onBreak = function()
				deployable.alive = false
			end,
		})
		CombatService.effect("DomeUp", {
			part = barrier.part,
			position = ground,
			radius = def.radius,
			duration = def.lifetime,
			color = teamColor(ctx.team),
		})
	else
		local flat = Vector3.new(ctx.dir.X, 0, ctx.dir.Z)
		flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
		local size = def.size or Vector3.new(14, 8, 2.5)
		local cframe = CFrame.lookAt(ground, ground + flat) * CFrame.new(0, size.Y / 2 - 0.5, 0)
		barrier = Barriers.createStatic({
			team = ctx.team,
			cframe = cframe,
			size = size,
			shape = "Block",
			color = Color3.fromRGB(150, 104, 72),
			material = Enum.Material.Slate,
			health = def.health,
			collide = true,
			onBreak = function()
				deployable.alive = false
				CombatService.effect("Erupt", { position = ground, radius = size.X / 2, color = ctx.hero.color })
				if deployable.onGone then
					deployable.onGone()
				end
			end,
		})
		CombatService.effect("WallUp", { part = barrier.part, position = ground, size = size, color = ctx.hero.color })
		deployable.cframe = cframe
		deployable.size = size
	end
	function deployable.destroy()
		deployable.alive = false
		Barriers.remove(barrier)
		if deployable.onGone then
			deployable.onGone()
		end
	end
	task.delay(def.lifetime, function()
		if deployable.alive then
			deployable.destroy()
		end
	end)
	return deployable
end

local function createDeployable(ctx, def, ground: Vector3)
	if def.kind == "Dome" or def.kind == "Wall" then
		return createBarrierDeployable(ctx, def, ground)
	end
	local model = Instance.new("Model")
	model.Name = def.kind
	local color = ctx.hero.color
	local flat = CFrame.new(ground) * CFrame.Angles(0, 0, math.rad(90))

	newPart({
		Name = "Plate",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, 2.6, 2.6),
		CFrame = flat + Vector3.new(0, 0.15, 0),
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(45, 40, 35),
	}).Parent = model
	for i = 1, 6 do
		local angle = i / 6 * math.pi * 2
		newPart({
			Name = "Tooth",
			Size = Vector3.new(0.2, 0.6, 0.2),
			CFrame = CFrame.new(ground + Vector3.new(math.cos(angle) * 1.1, 0.5, math.sin(angle) * 1.1)),
			Material = Enum.Material.Neon,
			Color = color,
		}).Parent = model
	end
	model.Parent = CombatService.effectsFolder

	local deployable = { model = model, alive = true }
	function deployable.destroy()
		deployable.alive = false
		model:Destroy()
	end

	local team, player = ctx.team, ctx.player
	task.spawn(function()
		local endTime = now() + def.lifetime
		while deployable.alive and now() < endTime do
			local victims = CombatService.enemiesInRadius(team, ground, def.triggerRadius)
			if #victims > 0 then
				for _, enemy in victims do
					CombatService.damage(player, enemy, def.damage or 0, { ability = def.arabic })
					if def.stun then
						StatusService.stun(enemy, def.stun)
					end
					if def.reveal then
						StatusService.reveal(enemy, def.reveal)
					end
				end
				CombatService.effect("Explosion", { position = ground, radius = def.triggerRadius, color = color })
				break
			end
			task.wait(0.1)
		end
		if deployable.alive then
			deployable.destroy()
		end
	end)
	return deployable
end

local function clearDeployables(state)
	for _, list in state.deployables do
		for _, deployable in list do
			if deployable.alive then
				deployable.destroy()
			end
		end
	end
	state.deployables = {}
end

---------------------------------------------------------------------------
-- Ability types
---------------------------------------------------------------------------

local handlers = {}
local holdHandlers = {}
local startRage -- defined below (used by Buff)
local fireCounterWave -- defined below (used by Buff)
local fireProjectiles, teleportTo, reaperCircle, endReaperStep -- defined below (Hassad)
local startVortex, endVanish -- defined below (Siraj)
local reviveHandler = nil -- set by HeroService: (player, team, position) -> number revived

function AbilityService.setReviveHandler(callback)
	reviveHandler = callback
end

-- These types send their animation inside their own effect (Swing / Tracer / Launch)
local ANIM_SENT_ELSEWHERE = { Melee = true, Hitscan = true, Projectile = true }

-- Combo step for this swing. The client predicts the step so its own swing
-- starts at once; the hint is used only if it is the next step or a restart.
local function nextComboStep(state, def, hint): number
	if not def.combo then
		state.combo = 1
		return 1
	end
	local count = def.combo.count
	local expired = now() - (state.lastMelee or 0) > def.combo.window + Config.MeleeComboGrace
	local expected = if expired then 1 else (state.combo or 0) % count + 1
	local step = expected
	if typeof(hint) == "number" and hint == math.floor(hint) and hint >= 1 and hint <= count then
		if hint == expected or hint == 1 then
			step = hint
		end
	end
	state.combo = step
	return step
end

-- Damage multiplier and crit flag for one melee hit
local function meleeBonus(ctx, def, target: Model, along: number, flags)
	local state = ctx.state
	local mult, crit = 1, false
	local targetRoot = CombatService.getRoot(target)
	if targetRoot then
		local offset = Vector3.new(ctx.root.Position.X - targetRoot.Position.X, 0, ctx.root.Position.Z - targetRoot.Position.Z)
		-- Backstab: the attacker is behind the target
		if def.backstab and offset.Magnitude > 0.1 and flatLook(targetRoot):Dot(offset.Unit) < -0.3 then
			mult += def.backstab
			crit = true
		end
		-- Scythe edge: hit with the outer part of the blade
		if def.edgeBonus and along >= def.edgeBonus.from then
			mult *= def.edgeBonus.mult
			crit = true
		end
	end
	if flags.followUp then
		mult *= def.followUp.mult
		crit = true
	end
	if flags.empowered then
		mult *= state.empoweredMult or 2
		crit = true
	end
	if flags.rage then
		mult *= state.rageMult or 1.3
	end
	return mult, crit
end

-- A weapon swing: the hit test follows the weapon through the swing (MeleeSweep).
local function weaponSwing(ctx, def, extra)
	local state = ctx.state
	local step = nextComboStep(state, def, extra and extra.step)
	local damage = def.damage
	if def.combo and step == def.combo.count then
		damage = def.combo.finisher
	end
	state.lastMelee = now()

	local styleName = SwingStyles.forAbility(def, step)
	local style = SwingStyles.get(styleName)
	local duration = style.duration
	-- The client started its swing when it clicked; start the server's copy at
	-- the same moment (up to a limit) so the blade is in the same place.
	local started = now()
	local predicted = extra and typeof(extra.t) == "number"
	if predicted then
		started = math.clamp(extra.t, now() - Config.MeleeMaxRewind, now())
	end

	local heavy = damage > def.damage
	local finisher = def.combo ~= nil and step == def.combo.count
	if def.slashWave then
		-- Barq: every cut also sends a crescent of lightning forward. It only
		-- hurts enemies past the blade's reach (the blade itself hits closer ones).
		local wave = if finisher and def.slashWave.finisher then def.slashWave.finisher else def.slashWave
		local roll = if wave.rolls and wave.rolls[step] then math.rad(wave.rolls[step]) else nil
		local origin = ctx.root.Position + Vector3.new(0, 0.6, 0)
		local direction = directionFrom(ctx, origin, wave.range)
		local selfRoot = ctx.root
		task.delay(style.duration * (style.active and style.active[1] or 0.3), function()
			if not CombatService.isAlive(ctx.char) then
				return
			end
			Projectiles.fire({
				owner = ctx.player,
				team = ctx.team,
				origin = selfRoot.Position + Vector3.new(0, 0.6, 0),
				direction = direction,
				speed = wave.speed or 120,
				range = wave.range,
				hitRadius = 0.6,
				sweepRadius = wave.width or 2.2,
				visual = "Slash",
				scale = wave.scale,
				roll = roll,
				color = ctx.hero.color,
				pierce = true,
				damage = wave.damage,
				ignore = { ctx.char },
				onHitUnit = function(model)
					local root = CombatService.getRoot(model)
					if root and (root.Position - selfRoot.Position).Magnitude > def.range then
						CombatService.damage(ctx.player, model, wave.damage, { ability = def.arabic })
					end
				end,
			})
		end)
	end
	CombatService.effect("Swing", {
		model = ctx.char,
		style = styleName,
		origin = ctx.head.Position,
		direction = ctx.dir,
		range = def.range,
		arc = def.arc,
		color = ctx.hero.color,
		heavy = heavy,
		predicted = predicted,
	})

	local player, char, team, hero = ctx.player, ctx.char, ctx.team, ctx.hero
	local landed = false
	-- Bonuses active when the swing starts apply to every target it hits.
	-- Hassad's pull-then-strike also counts for a swing that starts a little
	-- after the window (the buffered click right after the pull).
	local t0 = now()
	local flags = {
		empowered = t0 < (state.empoweredUntil or 0),
		followUp = def.followUp ~= nil and t0 < (state.followUpUntil or 0) + Config.MeleeBuffer,
		rage = t0 < (state.rageUntil or 0),
	}
	MeleeSweep.start({
		character = char,
		team = team,
		style = style,
		duration = duration,
		started = started,
		radius = def.hitRadius or Config.MeleeHitRadius,
		fromGrip = def.hitFromGrip == true,
		hitStop = Config.MeleeHitStop,
		onOpen = function()
			if now() < (state.rageUntil or 0) then
				-- Raging hammer blows send a shockwave forward
				local root = CombatService.getRoot(char)
				if root then
					local impact = root.Position + flatLook(root) * 5
					for _, enemy in CombatService.enemiesInRadius(team, impact, 9) do
						CombatService.damage(player, enemy, 300, { ability = def.arabic })
						StatusService.knockbackFrom(enemy, impact, 35, 18)
					end
					CombatService.effect("Shockwave", { position = impact - Vector3.new(0, 2.6, 0), radius = 9, color = hero.color })
				end
			end
		end,
		onBarrier = function(part, contact)
			Barriers.damage(part, damage, contact)
		end,
		onHit = function(target, contact, along)
			local mult, crit = meleeBonus(ctx, def, target, along, flags)
			local dealt = CombatService.damage(player, target, damage * mult, { ability = def.arabic, crit = crit })
			if def.lifesteal and dealt > 0 then
				CombatService.heal(player, char, dealt * def.lifesteal, { noCredit = true })
			end
			local root = CombatService.getRoot(char)
			local from = if root then root.Position else contact
			if def.launch then
				-- Sarim's rising cut throws the target up
				StatusService.launch(target, def.launch)
			elseif finisher and def.combo.knockback then
				StatusService.knockbackFrom(target, from, def.combo.knockback, 14)
			elseif def.knockback then
				StatusService.knockbackFrom(target, from, def.knockback, 12)
			else
				StatusService.shove(target, from, def.shove or Config.MeleeShove)
			end
			if crit then
				CombatService.effect("Crit", { position = contact, color = hero.color })
			end
			CombatService.effect("MeleeHit", {
				attacker = char,
				target = target,
				position = contact,
				from = from,
				color = hero.color,
				crit = crit,
				heavy = heavy,
				style = styleName,
			})
			if not landed then
				-- Bonuses are spent once they land
				landed = true
				if flags.empowered then
					state.empoweredUntil = 0
				end
				if flags.followUp then
					state.followUpUntil = 0
				end
			end
		end,
	})
	return true
end

-- Barq's counter: a big lightning wave where he faces, tilted up or down as
-- he aimed when the guard started.
fireCounterWave = function(state, wave, abilityName: string)
	local character = state.player.Character
	local root = CombatService.getRoot(character)
	if not root or not wave then
		return
	end
	local team = CombatService.teamOfPlayer(state.player)
	local origin = root.Position + Vector3.new(0, 0.6, 0)
	local pitch = math.clamp(state.guardPitch or 0, -0.5, 0.5)
	local direction = flatLook(root) * math.sqrt(1 - pitch * pitch) + Vector3.new(0, pitch, 0)
	CombatService.effect("Swing", { model = character, style = "KatanaRight", color = state.hero.color, heavy = true })
	CombatService.effect("Launch", { position = origin, color = state.hero.color, sound = "Heavy", model = character })
	Projectiles.fire({
		owner = state.player,
		team = team,
		origin = origin,
		direction = direction,
		speed = wave.speed,
		range = wave.range,
		hitRadius = 0.6,
		sweepRadius = wave.width,
		visual = "Slash",
		scale = wave.scale,
		color = state.hero.color,
		pierce = true,
		damage = wave.damage,
		ignore = { character },
		onHitUnit = function(model, position)
			CombatService.damage(state.player, model, wave.damage, { ability = abilityName, crit = true })
			CombatService.effect("Strike", { position = position, color = state.hero.color })
		end,
	})
end

handlers.Melee = function(ctx, def, _, extra)
	return weaponSwing(ctx, def, extra)
end

handlers.Hitscan = function(ctx, def)
	local state = ctx.state
	local mult = 1
	local eye = now() < (state.eyeUntil or 0)
	if def.scopeScaling and eye then
		-- Theeb's ultimate: every shot is fully charged
		mult = def.scopeScaling.maxMult
		if state.scopeStart then
			state.scopeStart = now()
		end
	elseif def.scopeScaling then
		local scaling = def.scopeScaling
		if state.scopeStart then
			mult = Combat.chargeMult(now() - state.scopeStart, scaling.chargeTime, scaling.minMult, scaling.maxMult)
			state.scopeStart = now() -- charge restarts after every scoped shot
		else
			mult = scaling.unscopedMult
		end
	end

	local braced = now() < (state.braceUntil or 0)
	for _ = 1, def.pellets or 1 do
		local dir = applySpread(ctx.dir, if braced then 0 else def.spread or 0)
		local ignore = { ctx.char }
		local hit, endPos
		-- With Theeb's ultimate the bullet goes on through bodies (not walls)
		for _ = 1, if eye then 4 else 1 do
			hit = CombatService.raycast(ctx.shotStart, dir * def.range, ctx.team, ignore)
			endPos = if hit then hit.position else ctx.shotStart + dir * def.range
			if hit then
				local distance = (hit.position - ctx.shotStart).Magnitude
				local damage = Combat.falloff(def.damage * mult, distance, def.falloffStart, def.falloffEnd, def.falloffMin)
				if hit.kind == "barrier" then
					Barriers.damage(hit.part, damage, hit.position)
				elseif hit.kind == "unit" then
					if hit.isHead then
						damage *= def.headMult or 1.5
					end
					CombatService.damage(ctx.player, hit.model, damage, { isHead = hit.isHead, ability = def.arabic })
				end
			end
			if not hit or hit.kind ~= "unit" then
				break
			end
			table.insert(ignore, hit.model)
		end
		CombatService.effect("Tracer", {
			from = ctx.muzzle,
			to = endPos,
			color = ctx.hero.color,
			width = if def.scopeScaling then 0.25 else 0.1,
			hit = hit ~= nil and hit.kind ~= "world",
			sound = if def.scopeScaling then "Sniper" else "Shot",
			model = ctx.char,
			anim = def.anim,
		})
	end
	return true
end

local function applyHitEffects(ctx, def, model: Model, position: Vector3, direction: Vector3)
	if def.damage then
		CombatService.damage(ctx.player, model, def.damage, { ability = def.arabic })
	end
	if def.enablesFollowUp then
		ctx.state.followUpUntil = now() + def.enablesFollowUp
	end
	if def.stun then
		StatusService.stun(model, def.stun)
	end
	if def.slow then
		StatusService.slow(model, def.slow.mult, def.slow.duration)
	end
	if def.pull and ctx.root.Parent then
		-- Hassad's hook: the enemy lands just in front of him, in scythe reach
		StatusService.pullTo(model, ctx.root.Position + flatLook(ctx.root) * (def.pullTo or 0), def.pull)
	end
	if def.knockback then
		StatusService.knockbackFrom(model, position - direction * 3, def.knockback, 15)
	end
	if def.poison then
		StatusService.poison(model, ctx.player, def.poison, def.arabic)
	end
	if def.lightMark and CombatService.isAlive(model) then
		StatusService.addLightMark(model, ctx.player, def.lightMark.max, def.lightMark.duration)
	end
end

local function setMode(ctx, nextMode: string): boolean
	local state = ctx.state
	local def = state.hero.abilities.Secondary
	if state.mode == nextMode then
		return true
	end
	if nextMode == def.shieldMode then
		if not raiseShield(state, def.shield, "Secondary") then
			return false
		end
	else
		lowerShield(state)
	end
	state.mode = nextMode
	ctx.player:SetAttribute("Mode", nextMode)
	WeaponModels.setForm(ctx.char:FindFirstChildOfClass("Tool"), nextMode)
	CombatService.effect("AnimHold", {
		model = ctx.char,
		style = def.holdAnim or "Brace",
		on = nextMode == def.shieldMode,
	})
	CombatService.effect("Swing", { model = ctx.char, style = "Bash", color = ctx.hero.color })
	CombatService.effect("Sparks", { position = ctx.root.Position + ctx.root.CFrame.LookVector * 2, color = ctx.hero.color })
	-- Each form has its own abilities: refresh every slot on the HUD
	for _, slot in Heroes.Slots do
		sendState(state, slot)
	end
	return true
end

handlers.Projectile = function(ctx, def, slot)
	if slot == "Primary" and now() < (ctx.state.stepUntil or 0) then
		-- Hassad's step: the first attack becomes a circle of the scythe around him
		return reaperCircle(ctx)
	end
	local origin = ctx.muzzle
	if def.fromOrb and ctx.state.orb then
		origin = ctx.state.orb.Position
	end
	local baseDirection = directionFrom(ctx, origin, def.range)
	if def.flat then
		-- Ground waves (Ghaith's flood) run level along the floor
		local flat = Vector3.new(baseDirection.X, 0, baseDirection.Z)
		baseDirection = if flat.Magnitude > 0.01 then flat.Unit else flatLook(ctx.root)
		origin = ctx.root.Position
	end
	if def.lob then
		-- Lobbed shots (Ghaith's splash) leave a little upward so they arc onto the target
		baseDirection = (baseDirection + Vector3.new(0, def.lob, 0)).Unit
	end
	if def.forceMode and slot == "Ultimate" and ctx.state.mode ~= def.forceMode then
		-- Sarim's wave is a sword technique: the shield goes away for it
		setMode(ctx, def.forceMode)
	end
	local launchSounds = {
		Rocket = "Rocket",
		Spear = "Throw",
		Scythe = "Throw",
		Wave = "Heavy",
		Star = "Magic",
		Bolt = "Magic",
		LightOrb = "Magic",
		LightBall = "Magic",
		Arrow = "Bow",
		Water = "Water",
	}
	-- Alternating throws (Hassad's right and left reaps): each has its own swing and tilt
	local anim, roll = def.anim, nil
	if def.swings then
		local step = (ctx.state.throwStep or 0) % #def.swings + 1
		if now() - (ctx.state.lastThrow or 0) > 1.2 then
			step = 1
		end
		ctx.state.throwStep = step
		ctx.state.lastThrow = now()
		anim = def.swings[step]
		roll = if def.rolls and def.rolls[step] then math.rad(def.rolls[step]) else nil
	end
	CombatService.effect("Launch", {
		position = origin,
		color = ctx.hero.color,
		sound = launchSounds[def.visual or ""] or "Throw",
		model = ctx.char,
		anim = anim,
	})
	if def.fireDelay then
		-- The projectile leaves at the strike of the swing, from where the hero is then
		local state, life = ctx.state, ctx.state.lifeId
		task.delay(def.fireDelay, function()
			if state.lifeId == life and CombatService.isAlive(ctx.char) then
				local start = ctx.root.Position + Vector3.new(0, 0.8, 0)
				local direction = directionFrom(ctx, start, def.range)
				fireProjectiles(ctx, def, start, direction, roll)
			end
		end)
		return true
	end
	fireProjectiles(ctx, def, origin, baseDirection, roll)
	return true
end

-- Fires one projectile ability's shots (several in a fan when def.count > 1).
fireProjectiles = function(ctx, def, origin: Vector3, baseDirection: Vector3, roll: number?)
	local count = def.count or 1
	for index = 1, count do
		local direction = baseDirection
		if count > 1 then
			-- Fan the shots out sideways
			local spread = math.rad(def.spreadDeg or 8)
			local offset = (index - (count + 1) / 2) / ((count - 1) / 2) * spread
			direction = CFrame.fromAxisAngle(Vector3.yAxis, offset):VectorToWorldSpace(baseDirection)
		end
		Projectiles.fire({
			owner = ctx.player,
			team = ctx.team,
			origin = origin,
			direction = direction,
			hitAllies = def.healAllies ~= nil or def.splashHeal ~= nil,
			onHitAlly = if def.healAllies
				then function(model, position)
					CombatService.heal(ctx.player, model, def.healAllies)
					CombatService.effect("HealHit", { position = position, color = ctx.hero.color })
				end
				else nil,
			speed = def.speed,
			range = def.range,
			hitRadius = def.hitRadius,
			sweepRadius = def.sweepRadius,
			gravity = def.gravity,
			visual = def.visual,
			scale = def.scale,
			roll = roll,
			spinSpeed = def.spinSpeed,
			color = ctx.hero.color,
			pierce = def.pierce,
			damage = def.damage or def.splashDamage,
			chainOwner = if def.chain then ctx.char else nil,
			explodeAtEnd = def.splashRadius ~= nil or def.teleportOnImpact == true or def.vortex ~= nil,
			ignore = { ctx.char },
			onHitUnit = function(model, position)
				applyHitEffects(ctx, def, model, position, direction)
			end,
			onImpact = function(position, directModel)
				if def.teleportOnImpact then
					teleportTo(ctx, position, direction)
				end
				if def.vortex then
					startVortex(ctx, position, def.vortex)
				end
				if def.splashHeal then
					-- Ghaith's splash: heals allies and hurts enemies where it lands
					for _, enemy in CombatService.enemiesInRadius(ctx.team, position, def.splashRadius) do
						CombatService.damage(ctx.player, enemy, def.splashDamage, { ability = def.arabic })
					end
					for _, ally in CombatService.alliesInRadius(ctx.team, position, def.splashRadius) do
						if ally ~= ctx.char then
							CombatService.heal(ctx.player, ally, def.splashHeal)
						end
					end
					CombatService.effect("Area", { position = position, radius = def.splashRadius, duration = 0.5, color = ctx.hero.color, style = "Splash" })
				elseif def.splashRadius then
					for _, enemy in CombatService.enemiesInRadius(ctx.team, position, def.splashRadius) do
						if enemy ~= directModel then
							CombatService.damage(ctx.player, enemy, def.splashDamage or 0, { ability = def.arabic })
						end
					end
					CombatService.effect("Explosion", { position = position, radius = def.splashRadius, color = ctx.hero.color })
				end
			end,
		})
	end
end

-- Hassad's hurl: he appears where his scythe came down, facing the way it flew.
teleportTo = function(ctx, position: Vector3, direction: Vector3)
	if ctx.state.lifeId ~= ctx.lifeId or not CombatService.isAlive(ctx.char) then
		return
	end
	local flat = Vector3.new(direction.X, 0, direction.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else flatLook(ctx.root)
	-- Stand just short of the impact (never inside the wall it hit), on the floor
	local spot = position - flat * 2.5
	local ground = groundBelow(spot + Vector3.new(0, 4, 0), ctx)
	local humanoid = ctx.char:FindFirstChildOfClass("Humanoid")
	local standHeight = ctx.root.Size.Y / 2 + (if humanoid then humanoid.HipHeight else 2)
	local destination = if ground then ground + Vector3.new(0, standHeight + 0.2, 0) else spot
	local from = ctx.root.Position
	ctx.char:PivotTo(CFrame.lookAt(destination, destination + flat))
	ctx.root.AssemblyLinearVelocity = Vector3.zero
	CombatService.effect("ShadowTravel", { from = from, to = destination, model = ctx.char, color = ctx.hero.color })
end

-- Hassad's step strike: one wide circle of the scythe that stuns, and the step ends.
reaperCircle = function(ctx)
	local state = ctx.state
	local stepDef = getAbility(state, "Mobility")
	local strike = stepDef and stepDef.empowered
	endReaperStep(state)
	if not strike then
		return true
	end
	local center = ctx.root.Position
	for _, enemy in CombatService.enemiesInRadius(ctx.team, center, strike.radius) do
		CombatService.damage(ctx.player, enemy, strike.damage, { ability = stepDef.arabic, crit = true })
		StatusService.stun(enemy, strike.stun)
	end
	CombatService.effect("Area", {
		position = center - Vector3.new(0, 2.6, 0),
		follow = ctx.char,
		radius = strike.radius,
		duration = 0.45,
		color = ctx.hero.color,
		style = "Reap",
		heavy = true,
	})
	return true
end

endReaperStep = function(state)
	state.stepUntil = 0
	local character = state.player.Character
	if character then
		character:SetAttribute("StepUntil", 0)
		StatusService.setSpeedMod(character, "ReaperStep", nil)
	end
end

handlers.Dash = function(ctx, def)
	if def.invulnerable then
		StatusService.invulnerable(ctx.char, def.duration + 0.05)
	end
	if def.selfHeal then
		CombatService.heal(ctx.player, ctx.char, def.selfHeal, { noCredit = true })
	end
	if def.endBurst then
		-- Rocks burst out of the ground where the dash ends (Sakhr)
		local state, life = ctx.state, ctx.state.lifeId
		task.delay(def.duration + 0.05, function()
			if state.lifeId ~= life or not CombatService.isAlive(ctx.char) then
				return
			end
			local position = ctx.root.Position
			for _, enemy in CombatService.enemiesInRadius(ctx.team, position, def.endBurst.radius) do
				CombatService.damage(ctx.player, enemy, def.endBurst.damage or 0, { ability = def.arabic })
				if def.endBurst.slow then
					StatusService.slow(enemy, def.endBurst.slow.mult, def.endBurst.slow.duration)
				end
				if def.endBurst.stun then
					StatusService.stun(enemy, def.endBurst.stun)
				end
			end
			CombatService.effect("Erupt", { position = position - Vector3.new(0, 2.6, 0), radius = def.endBurst.radius, color = ctx.hero.color })
		end)
	end
	local shade = now() < (ctx.state.shadeUntil or 0)
	if (def.damage and not shade) or def.knockback or def.stun or def.carry then
		local state, life = ctx.state, ctx.state.lifeId
		-- Tuwaiq: what the shield stored is spent on this charge
		local bonus = 0
		if def.carry and (state.storedDamage or 0) > 0 then
			bonus = state.storedDamage
			state.storedDamage = 0
			ctx.player:SetAttribute("StoredDamage", 0)
		end
		local forward = flatLook(ctx.root)
		local dashSpeed = def.distance / def.duration
		task.spawn(function()
			local hitSet = {}
			local carried = {} -- [enemy] = true while it is pushed along in front
			local endTime = now() + def.duration + 0.2
			local lastPush = 0
			local function slamIntoWall(enemy)
				carried[enemy] = nil
				CombatService.damage(ctx.player, enemy, def.carry.wallDamage, { ability = def.arabic, crit = true })
				StatusService.stun(enemy, def.carry.wallStun)
				local enemyRoot = CombatService.getRoot(enemy)
				if enemyRoot then
					CombatService.effect("Shockwave", { position = enemyRoot.Position, radius = 5, color = ctx.hero.color })
					CombatService.effect("Crit", { position = enemyRoot.Position, color = ctx.hero.color })
				end
			end
			while now() < endTime and state.lifeId == life and CombatService.isAlive(ctx.char) do
				for _, enemy in CombatService.enemiesInRadius(ctx.team, ctx.root.Position, def.hitRadius or 4.5) do
					if not hitSet[enemy] then
						hitSet[enemy] = true
						if def.damage then
							CombatService.damage(ctx.player, enemy, def.damage + bonus, { ability = def.arabic, crit = bonus > 0 })
							local enemyRoot = CombatService.getRoot(enemy)
							if enemyRoot then
								CombatService.effect("Sparks", { position = enemyRoot.Position, color = ctx.hero.color })
							end
						end
						if def.carry then
							carried[enemy] = true
						elseif def.knockback then
							StatusService.impulse(enemy, flatLook(ctx.root) * def.knockback + Vector3.new(0, 18, 0))
						end
						if def.stun then
							StatusService.stun(enemy, def.stun)
						end
					end
				end
				if def.carry then
					-- Push carried enemies along with the charge; a wall in their way pins them
					local push = now() - lastPush > 0.1
					if push then
						lastPush = now()
					end
					for enemy in carried do
						local enemyRoot = CombatService.getRoot(enemy)
						if not enemyRoot or not CombatService.isAlive(enemy) then
							carried[enemy] = nil
						else
							local wall = CombatService.raycast(enemyRoot.Position, forward * 3.2, ctx.team, { ctx.char, enemy }, true)
							if wall and wall.kind == "world" then
								slamIntoWall(enemy)
							elseif push then
								StatusService.impulse(enemy, forward * dashSpeed + Vector3.new(0, 6, 0))
							end
						end
					end
				end
				task.wait()
			end
		end)
	end
	CombatService.effect("Dash", { model = ctx.char, duration = def.duration, color = ctx.hero.color, spin = def.spin and not shade })
	if def.damage and not def.spin then
		-- Damaging dashes also swing the weapon (Tuwaiq's shield charge)
		CombatService.effect("Swing", {
			model = ctx.char,
			style = if ctx.hero.weapon == "SpearShield" then "Bash" else "Stab",
			color = ctx.hero.color,
		})
	end
	return true
end

-- The enemy the client chose for a targeted leap or lunge, if it is a real,
-- living enemy roughly where the crosshair points and within range.
local function validTarget(ctx, target, range: number): Model?
	if typeof(target) ~= "Instance" or not target:IsA("Model") then
		return nil
	end
	if not CombatService.isEnemy(ctx.team, target) or not CombatService.isAlive(target) then
		return nil
	end
	local targetRoot = CombatService.getRoot(target)
	if not targetRoot then
		return nil
	end
	local offset = targetRoot.Position - ctx.root.Position
	if offset.Magnitude > range + 4 then
		return nil
	end
	local toTarget = targetRoot.Position - ctx.shotStart
	if toTarget.Magnitude > 0.1 and toTarget.Unit:Dot(ctx.dir) < math.cos(math.rad(25)) then
		return nil
	end
	return target
end

handlers.Leap = function(ctx, def, _, extra)
	local state, life = ctx.state, ctx.state.lifeId
	local target = if def.targetRange and extra then validTarget(ctx, extra.target, def.targetRange) else nil
	if def.takeoffBlast then
		-- Raad: a blast under his feet throws him up and hurts whoever is close
		local position = ctx.root.Position
		for _, enemy in CombatService.enemiesInRadius(ctx.team, position, def.takeoffBlast.radius) do
			CombatService.damage(ctx.player, enemy, def.takeoffBlast.damage, { ability = def.arabic })
			StatusService.knockbackFrom(enemy, position, 30, 20)
		end
		CombatService.effect("Explosion", { position = position - Vector3.new(0, 2, 0), radius = def.takeoffBlast.radius, color = ctx.hero.color })
	end
	if not def.damage then
		CombatService.effect("Dash", { model = ctx.char, duration = 0.4, color = ctx.hero.color })
	end
	task.spawn(function()
		task.wait(0.3)
		local start = now()
		while now() - start < 2.5 and state.lifeId == life and CombatService.isAlive(ctx.char) do
			if isGrounded(ctx) then
				break
			end
			task.wait()
		end
		if state.lifeId ~= life or not CombatService.isAlive(ctx.char) then
			return
		end
		if def.afterSpeed then
			-- Reem: a burst of speed on landing to get away
			local character, boost = ctx.char, def.afterSpeed
			StatusService.setSpeedMod(character, "LeapBoost", boost.mult)
			CombatService.effect("Buff", { model = character, color = ctx.hero.color, duration = boost.duration, kind = "Speed" })
			task.delay(boost.duration, function()
				if state.lifeId == life and character.Parent then
					StatusService.setSpeedMod(character, "LeapBoost", nil)
				end
			end)
		end
		if not def.damage then
			return
		end
		local position = ctx.root.Position
		CombatService.effect("Anim", { model = ctx.char, style = "Slam" })
		for _, enemy in CombatService.enemiesInRadius(ctx.team, position, def.radius) do
			CombatService.damage(ctx.player, enemy, def.damage, { ability = def.arabic })
			if def.slow then
				StatusService.slow(enemy, def.slow.mult, def.slow.duration)
			end
			if def.stun then
				StatusService.stun(enemy, def.stun)
			end
			if enemy == target then
				-- Pounced on: pinned under the hero instead of thrown away
				StatusService.stun(enemy, def.pounceStun or 0.5)
			elseif def.landKnockback ~= 0 then
				StatusService.knockbackFrom(enemy, position, def.landKnockback or 30, 25)
			end
		end
		if target and CombatService.isAlive(target) and not table.find(CombatService.enemiesInRadius(ctx.team, position, def.radius), target) then
			-- Landed a little short of a moving target: still catch it close by
			local targetRoot = CombatService.getRoot(target)
			if targetRoot and (targetRoot.Position - position).Magnitude <= def.radius + 3 then
				CombatService.damage(ctx.player, target, def.damage, { ability = def.arabic })
				StatusService.stun(target, def.pounceStun or 0.5)
			end
		end
		CombatService.effect("Shockwave", {
			position = position - Vector3.new(0, 2.5, 0),
			radius = def.radius,
			color = ctx.hero.color,
		})
	end)
	return true
end

-- Hover is pure movement: the client moves, the server just tracks the cooldown.
handlers.Hover = function(ctx, def)
	CombatService.effect("Float", { model = ctx.char, duration = def.duration, color = ctx.hero.color, kind = "Hover" })
	return true
end

handlers.ModeSwitch = function(ctx, def)
	local nextMode = if ctx.state.mode == def.modes[1] then def.modes[2] else def.modes[1]
	return setMode(ctx, nextMode)
end

handlers.AreaEffect = function(ctx, def, slot)
	local state, life = ctx.state, ctx.state.lifeId
	local fromUltimate = slot == "Ultimate"
	local getCenter
	local followModel = if def.at == "self" then ctx.char else nil
	local ally = if def.at == "allyOrAim"
		then CombatService.findInCrosshair(ctx.team, ctx.shotStart, ctx.dir, def.maxRange or 45, true, 12, ctx.char)
		else nil
	if ally then
		-- Ghaith's cloud follows the ally it was cast on
		followModel = ally
		local last = CombatService.getRoot(ally).Position
		getCenter = function()
			local allyRoot = CombatService.getRoot(ally)
			if allyRoot and CombatService.isAlive(ally) then
				last = allyRoot.Position
			end
			return last
		end
	elseif def.at == "aim" or def.at == "allyOrAim" then
		local point = aimPoint(ctx, def.maxRange or 60)
		local ground = groundBelow(point + Vector3.new(0, 3, 0), ctx) or point
		getCenter = function()
			return ground
		end
	elseif def.at == "orb" then
		if not state.orb then
			return false
		end
		local position = state.orb.Position
		getCenter = function()
			return position
		end
	else
		getCenter = function()
			return ctx.root.Position
		end
	end

	local tick = def.tick or 0.25
	local stunned = {}
	local function apply(center: Vector3)
		for _, enemy in CombatService.enemiesInRadius(ctx.team, center, def.radius) do
			if def.damagePerTick then
				local dealt = CombatService.damage(ctx.player, enemy, def.damagePerTick, { ability = def.arabic })
				if def.lifesteal and dealt > 0 and ctx.char.Parent then
					CombatService.heal(ctx.player, ctx.char, dealt * def.lifesteal, { noCredit = true })
				end
			end
			if def.stun and not stunned[enemy] then
				stunned[enemy] = true
				StatusService.stun(enemy, def.stun, fromUltimate)
			end
			if def.slow then
				StatusService.slow(enemy, def.slow, tick + 0.25)
			end
			if def.strikes and math.random() < def.strikes.chance then
				-- Lightning from the storm
				CombatService.damage(ctx.player, enemy, def.strikes.damage, { ability = def.arabic })
				local enemyRoot = CombatService.getRoot(enemy)
				if enemyRoot then
					CombatService.effect("Strike", { position = enemyRoot.Position, color = ctx.hero.color })
				end
			end
		end
		if def.healPerTick or def.damageReduction then
			for _, ally in CombatService.alliesInRadius(ctx.team, center, def.radius) do
				if def.healPerTick then
					CombatService.heal(ctx.player, ally, def.healPerTick)
				end
				if def.damageReduction then
					StatusService.damageReduction(ally, def.damageReduction, tick + 0.15)
				end
			end
		end
	end

	local duration = def.duration or 0
	CombatService.effect("Area", {
		position = getCenter(),
		follow = followModel,
		radius = def.radius,
		duration = math.max(duration, 0.5),
		color = ctx.hero.color,
		style = def.visual,
	})

	if duration <= 0 then
		apply(getCenter())
		return true
	end

	task.spawn(function()
		local elapsed = 0
		-- Aimed areas (Raad's barrage) keep going even if the caster dies
		while elapsed < duration and (def.at ~= "self" or (state.lifeId == life and CombatService.isAlive(ctx.char))) do
			apply(getCenter())
			task.wait(tick)
			elapsed += tick
		end
	end)
	return true
end

handlers.Deployable = function(ctx, def, slot)
	local state = ctx.state
	local point = if def.at == "self" then ctx.root.Position else aimPoint(ctx, def.maxRange)
	local ground = groundBelow(point + Vector3.new(0, 2, 0), ctx)
	if not ground then
		return false
	end
	local list = state.deployables[slot]
	if not list then
		list = {}
		state.deployables[slot] = list
	end
	while #list >= (def.max or 1) do
		local old = table.remove(list, 1)
		if old.alive then
			old.destroy()
		end
	end
	local deployable = createDeployable(ctx, def, ground)
	table.insert(list, deployable)
	if def.detonate and deployable.cframe then
		-- Sakhr: press again to blow the wall forward into whoever is behind it
		local blast = def.detonate
		deployable.onGone = function()
			if state.recast[slot] then
				setRecast(state, slot, nil)
			end
		end
		setRecast(state, slot, function(recastCtx)
			if not deployable.alive then
				return
			end
			local frame, size = deployable.cframe, deployable.size
			deployable.destroy()
			-- The blast goes away from Sakhr, whichever side of the wall he stands on
			local side = if (recastCtx.root.Position - frame.Position):Dot(frame.LookVector) > 0 then -1 else 1
			local push = frame.LookVector * side
			local center = frame.Position + push * (blast.depth / 2)
			for _, enemy in CombatService.enemiesInRadius(ctx.team, center, math.max(size.X / 2, blast.depth / 2) + 1) do
				local enemyRoot = CombatService.getRoot(enemy)
				local rel = enemyRoot.Position - frame.Position
				if math.abs(rel:Dot(frame.RightVector)) <= size.X / 2 + 1.5 and rel:Dot(push) >= -1.5 and rel:Dot(push) <= blast.depth then
					CombatService.damage(ctx.player, enemy, blast.damage, { ability = def.arabic })
					StatusService.slow(enemy, blast.slow.mult, blast.slow.duration)
					StatusService.knockbackFrom(enemy, frame.Position, blast.knockback or 30, 15)
				end
			end
			for i = -1, 1 do
				CombatService.effect("Erupt", {
					position = frame.Position + frame.RightVector * (i * size.X / 3) + push * 4 - Vector3.new(0, size.Y / 2 - 0.5, 0),
					radius = 5,
					color = ctx.hero.color,
				})
			end
			CombatService.effect("Explosion", { position = center, radius = blast.depth / 2, color = ctx.hero.color })
		end)
	end
	return true
end

-- Dirgham's ultimate: grows bigger, takes less damage, hits harder
startRage = function(ctx, def)
	local state, life, character = ctx.state, ctx.state.lifeId, ctx.char
	state.rageUntil = now() + def.duration
	state.rageMult = def.damageMult or 1.3
	character:SetAttribute("RageUntil", state.rageUntil)
	StatusService.damageReduction(character, def.value or 0.5, def.duration)
	StatusService.setSpeedMod(character, "Rage", def.speedMult or 1.15)
	pcall(function()
		character:ScaleTo(def.scale or 1.35)
	end)
	CombatService.effect("Rage", { model = character, duration = def.duration, color = ctx.hero.color })
	task.delay(def.duration, function()
		if state.lifeId ~= life or not character.Parent then
			return
		end
		state.rageUntil = 0
		StatusService.setSpeedMod(character, "Rage", nil)
		pcall(function()
			character:ScaleTo(1)
		end)
	end)
end

handlers.Buff = function(ctx, def)
	local targets = {}
	if def.target == "self" then
		targets = { ctx.char }
	elseif def.target == "enemyCrosshair" then
		local target = CombatService.findInCrosshair(ctx.team, ctx.shotStart, ctx.dir, def.range or 40, false, 8, ctx.char)
		if not target then
			return false
		end
		targets = { target }
	elseif def.target == "allEnemies" then
		targets = CombatService.enemiesOf(ctx.team)
	elseif def.target == "allAllies" then
		targets = CombatService.alliesOf(ctx.team)
	elseif def.target == "allyCrosshair" then
		-- The ally you aim at, or yourself if nobody is there
		local ally = CombatService.findInCrosshair(ctx.team, ctx.shotStart, ctx.dir, def.range or 40, true, 12, ctx.char)
		targets = { ally or ctx.char }
	end

	for _, target in targets do
		local effect = def.effect
		if effect == "Overshield" then
			StatusService.overshield(target, def.value, def.duration)
		elseif effect == "DamageReduction" then
			StatusService.damageReduction(target, def.value, def.duration)
			if def.perfectParry then
				target:SetAttribute("ParryUntil", now() + def.duration)
				ctx.state.parryDef = def.perfectParry
			end
		elseif effect == "FireRate" then
			ctx.state.fireRateMult = def.value
			ctx.state.fireRateUntil = now() + def.duration
			ctx.player:SetAttribute("FireRateMult", def.value)
			ctx.player:SetAttribute("FireRateUntil", ctx.state.fireRateUntil)
		elseif effect == "Mark" then
			StatusService.mark(target, def.value, def.duration)
		elseif effect == "Reveal" then
			StatusService.reveal(target, def.duration)
		elseif effect == "HealOverTime" then
			StatusService.addHealOverTime(ctx.player, target, def.value, def.duration)
		elseif effect == "Cleanse" then
			StatusService.cleanse(target)
			CombatService.heal(ctx.player, target, def.value or 0)
		elseif effect == "Immortal" then
			StatusService.immortal(target, def.duration)
		elseif effect == "Rage" then
			startRage(ctx, def)
		elseif effect == "Brace" then
			-- Raad plants the gun: no moving, less damage taken, a steady endless stream
			local state, life = ctx.state, ctx.state.lifeId
			state.braceUntil = now() + def.duration
			ctx.player:SetAttribute("BraceUntil", state.braceUntil)
			StatusService.setSpeedMod(target, "Brace", 0)
			StatusService.damageReduction(target, def.value, def.duration)
			local function endBrace()
				if state.lifeId ~= life then
					return
				end
				state.braceUntil = 0
				ctx.player:SetAttribute("BraceUntil", 0)
				if target.Parent then
					StatusService.setSpeedMod(target, "Brace", nil)
					target:SetAttribute("DRUntil", now())
				end
				setRecast(state, "Ability", nil)
			end
			setRecast(state, "Ability", function()
				endBrace()
			end)
			task.delay(def.duration, function()
				if state.braceUntil > 0 and now() >= state.braceUntil - 0.05 then
					endBrace()
				end
			end)
		elseif effect == "Guard" then
			-- Barq's counter guard: nothing gets through; a hit during it is answered
			-- with a strong wave when the guard ends
			local state, life = ctx.state, ctx.state.lifeId
			StatusService.invulnerable(target, def.duration)
			target:SetAttribute("ParryUntil", now() + def.duration)
			state.parryDef = { counter = true }
			state.counterArmed = false
			state.guardPitch = ctx.dir.Y
			CombatService.effect("AnimHold", { model = target, style = "Guard", on = true })
			task.delay(def.duration, function()
				if state.lifeId ~= life or not CombatService.isAlive(target) then
					return
				end
				CombatService.effect("AnimHold", { model = target, style = "Guard", on = false })
				target:SetAttribute("ParryUntil", 0)
				if state.counterArmed then
					state.counterArmed = false
					fireCounterWave(state, def.counter, def.arabic)
				end
			end)
		elseif effect == "Shade" then
			-- Barq becomes a shadow: untouchable and fast, but he cannot attack
			local state, life = ctx.state, ctx.state.lifeId
			state.shadeUntil = now() + def.duration
			target:SetAttribute("ShadeUntil", state.shadeUntil)
			StatusService.invulnerable(target, def.duration)
			StatusService.setSpeedMod(target, "Shade", def.speedMult or 1.4)
			task.delay(def.duration, function()
				if state.lifeId == life and target.Parent then
					StatusService.setSpeedMod(target, "Shade", nil)
				end
			end)
		elseif effect == "ReaperStep" then
			-- Hassad: fast and light on his feet; the first LMB becomes a circle strike
			local state, life = ctx.state, ctx.state.lifeId
			local untilTime = now() + def.duration
			state.stepUntil = untilTime
			target:SetAttribute("StepUntil", untilTime)
			StatusService.setSpeedMod(target, "ReaperStep", def.speedMult)
			task.delay(def.duration, function()
				if state.lifeId == life and state.stepUntil == untilTime then
					endReaperStep(state)
				end
			end)
		elseif effect == "Vanish" then
			-- Siraj: gone from enemy eyes (their clients hide him), and quicker; any attack ends it
			local state, life = ctx.state, ctx.state.lifeId
			local untilTime = now() + def.duration
			state.vanishUntil = untilTime
			target:SetAttribute("VanishUntil", untilTime)
			StatusService.setSpeedMod(target, "Vanish", def.speedMult)
			task.delay(def.duration, function()
				if state.lifeId == life and state.vanishUntil == untilTime then
					endVanish(state)
				end
			end)
		elseif effect == "WolfEye" then
			-- Theeb: every enemy shows through walls, shots charge at once and pierce bodies
			StatusService.reveal(target, def.duration)
		end
		if def.allyValue then
			-- Sarim's resolve also shields the allies around him
			for _, ally in CombatService.alliesInRadius(ctx.team, ctx.root.Position, def.allyRadius) do
				if ally ~= target then
					StatusService.overshield(ally, def.allyValue, def.duration)
					CombatService.effect("Buff", { model = ally, color = ctx.hero.color, duration = def.duration, kind = "Overshield" })
				end
			end
		end
		if def.ccImmune then
			StatusService.ccImmune(target, def.duration)
		end
		if effect ~= "Reveal" and effect ~= "Mark" and effect ~= "WolfEye" then
			CombatService.effect("Buff", { model = target, color = ctx.hero.color, duration = def.duration, kind = effect })
		end
	end
	if def.effect == "Reveal" or def.effect == "WolfEye" then
		CombatService.effect("Reveal", { team = ctx.team, duration = def.duration })
	end
	if def.effect == "WolfEye" then
		ctx.state.eyeUntil = now() + def.duration
		ctx.player:SetAttribute("EyeUntil", ctx.state.eyeUntil)
	end
	return true
end

handlers.Roar = function(ctx, def)
	for _, enemy in CombatService.enemiesInCone(ctx.team, ctx.head.Position, ctx.dir, def.range, def.arc, { ctx.char }) do
		if def.slow then
			StatusService.slow(enemy, def.slow.mult, def.slow.duration)
		end
		if def.mark then
			StatusService.mark(enemy, def.mark.value, def.mark.duration)
		end
	end
	if def.healPerHit then
		-- Dirgham: every enemy caught by the roar gives him health back
		local hits = #CombatService.enemiesInCone(ctx.team, ctx.head.Position, ctx.dir, def.range, def.arc, { ctx.char })
		if hits > 0 then
			CombatService.heal(ctx.player, ctx.char, def.healPerHit * hits, { noCredit = true })
			CombatService.effect("HealHit", { position = ctx.root.Position, color = ctx.hero.color })
		end
	end
	if def.allyShield then
		for _, ally in CombatService.alliesInRadius(ctx.team, ctx.root.Position, def.allyRadius or 15) do
			StatusService.overshield(ally, def.allyShield, def.shieldDuration or 5)
			CombatService.effect("Buff", { model = ally, color = ctx.hero.color, duration = def.shieldDuration or 5, kind = "Overshield" })
		end
	end
	CombatService.effect("Roar", {
		model = ctx.char,
		origin = ctx.head.Position,
		direction = ctx.dir,
		range = def.range,
		arc = def.arc,
		color = ctx.hero.color,
	})
	return true
end

handlers.Revive = function(ctx, def)
	local revived = if reviveHandler then reviveHandler(ctx.player, ctx.team, ctx.root.Position) else 0
	for _, ally in CombatService.alliesInRadius(ctx.team, ctx.root.Position, def.radius) do
		CombatService.heal(ctx.player, ally, def.heal)
	end
	CombatService.effect("Revive", {
		model = ctx.char,
		position = ctx.root.Position,
		radius = def.radius,
		color = ctx.hero.color,
		revived = revived,
	})
	return true
end

handlers.Attach = function(ctx, def)
	local target = CombatService.findInCrosshair(ctx.team, ctx.shotStart, ctx.dir, def.range, true, 12, ctx.char)
	ctx.state.orbTarget = target or ctx.char
	ctx.player:SetAttribute("OrbTarget", if target then target.Name else ctx.char.Name)
	return true
end

---------------------------------------------------------------------------
-- Siraj
---------------------------------------------------------------------------

endVanish = function(state)
	state.vanishUntil = 0
	local character = state.player.Character
	if character then
		character:SetAttribute("VanishUntil", 0)
		StatusService.setSpeedMod(character, "Vanish", nil)
	end
end

-- Touch of Light: heals the ally under the crosshair, and Siraj a little
handlers.Touch = function(ctx, def)
	local target = CombatService.findInCrosshair(ctx.team, ctx.shotStart, ctx.dir, def.range, true, def.angle or 7, ctx.char)
	if not target then
		return false
	end
	CombatService.heal(ctx.player, target, def.heal)
	CombatService.heal(ctx.player, ctx.char, def.selfHeal, { noCredit = true })
	CombatService.effect("Touch", { model = ctx.char, target = target, color = ctx.hero.color })
	return true
end

-- Ignition: burns every mark on enemies in front of him, and he takes their light
handlers.Ignite = function(ctx, def)
	local origin = ctx.shotStart
	local cosView = math.cos(math.rad(def.viewAngle or 55))
	local burned = {}
	local total = 0
	for _, enemy in CombatService.enemiesInRadius(ctx.team, ctx.root.Position, def.range) do
		local marks = StatusService.lightMarksOf(enemy, ctx.player)
		local enemyRoot = CombatService.getRoot(enemy)
		if marks > 0 and enemyRoot then
			local offset = enemyRoot.Position - origin
			local inView = offset.Magnitude < 4 or offset.Unit:Dot(ctx.dir) >= cosView
			if inView and CombatService.hasLineOfSight(origin, enemy, ctx.team, { ctx.char }) then
				table.insert(burned, { model = enemy, marks = marks })
				total += marks
			end
		end
	end
	if total == 0 then
		return false
	end
	for _, entry in burned do
		local enemy, marks = entry.model, entry.marks
		StatusService.takeLightMarks(enemy, ctx.player)
		local full = marks >= def.stunAt
		CombatService.damage(ctx.player, enemy, def.damagePerMark * marks, { ability = def.arabic, crit = full })
		if full then
			-- Four marks are hard to build: this stun is allowed its full second
			StatusService.stun(enemy, def.stun, true)
		end
		local enemyRoot = CombatService.getRoot(enemy)
		if enemyRoot then
			CombatService.effect("Ignite", {
				from = ctx.muzzle,
				position = enemyRoot.Position,
				marks = marks,
				full = full,
				color = ctx.hero.color,
			})
		end
	end
	local power = math.min(def.cap, def.perMark * total)
	StatusService.power(ctx.char, power, def.buffDuration)
	CombatService.heal(ctx.player, ctx.char, def.selfHealPerMark * total, { noCredit = true })
	CombatService.effect("Buff", { model = ctx.char, color = ctx.hero.color, duration = def.buffDuration, kind = "Power" })
	return true
end

-- Lantern Vortex: where the ball lands, enemies are dragged to its centre
startVortex = function(ctx, position: Vector3, spec)
	local ground = groundBelow(position + Vector3.new(0, 2, 0), ctx) or position
	CombatService.effect("Area", {
		position = ground,
		radius = spec.radius,
		duration = spec.duration,
		color = ctx.hero.color,
		style = "Vortex",
	})
	task.spawn(function()
		local elapsed = 0
		while elapsed < spec.duration do
			for _, enemy in CombatService.enemiesInRadius(ctx.team, ground, spec.radius) do
				local enemyRoot = CombatService.getRoot(enemy)
				if enemyRoot then
					local flat = Vector3.new(ground.X - enemyRoot.Position.X, 0, ground.Z - enemyRoot.Position.Z)
					-- Stronger at the edge, gentle near the centre so they settle there
					StatusService.drag(enemy, ground, math.clamp(flat.Magnitude * 4, 6, spec.pull))
				end
			end
			task.wait(spec.tick)
			elapsed += spec.tick
		end
	end)
end

handlers.ChainStrike = function(ctx, def)
	local state, life = ctx.state, ctx.state.lifeId
	local center = ctx.root.Position
	if #CombatService.enemiesInRadius(ctx.team, center, def.radius) == 0 then
		return false
	end
	StatusService.invulnerable(ctx.char, def.hits * def.interval + 0.3)
	task.spawn(function()
		local hitCount = {}
		for strike = 1, def.hits do
			if state.lifeId ~= life or not CombatService.isAlive(ctx.char) then
				return
			end
			local best, bestScore = nil, math.huge
			for _, enemy in CombatService.enemiesInRadius(ctx.team, center, def.radius) do
				local enemyRoot = CombatService.getRoot(enemy)
				-- Prefer enemies hit the fewest times, then the closest
				local score = (hitCount[enemy] or 0) * 1000 + (enemyRoot.Position - ctx.root.Position).Magnitude
				if score < bestScore then
					best, bestScore = enemy, score
				end
			end
			if not best then
				break
			end
			hitCount[best] = (hitCount[best] or 0) + 1
			local targetRoot = CombatService.getRoot(best)
			local behind = targetRoot.Position - flatLook(targetRoot) * 3.5
			local from = ctx.root.Position
			ctx.char:PivotTo(CFrame.lookAt(behind, Vector3.new(targetRoot.Position.X, behind.Y, targetRoot.Position.Z)))
			CombatService.damage(ctx.player, best, def.damage, { ability = def.arabic })
			CombatService.effect("Lightning", { from = from, to = behind, color = ctx.hero.color })
			CombatService.effect("Swing", {
				model = ctx.char,
				style = if strike % 2 == 0 then "SlashLeft" else "SlashRight",
				origin = behind + Vector3.new(0, 1.5, 0),
				direction = (targetRoot.Position - behind).Unit,
				range = 6,
				arc = 140,
				color = ctx.hero.color,
				hits = { targetRoot.Position },
			})
			task.wait(def.interval)
		end
	end)
	return true
end

-- Sakhr's ultimate: a ring of stone pillars. Enemies inside cannot walk out
-- (invisible fences join the pillars) but shots pass between the pillars.
-- Breaking a pillar opens the fences on both sides of it.
handlers.Prison = function(ctx, def)
	local point = aimPoint(ctx, def.maxRange)
	local center = groundBelow(point + Vector3.new(0, 3, 0), ctx)
	if not center then
		return false
	end
	for _, enemy in CombatService.enemiesInRadius(ctx.team, center, def.radius) do
		CombatService.damage(ctx.player, enemy, def.damage, { ability = def.arabic })
	end
	CombatService.effect("Erupt", { position = center, radius = def.radius, color = ctx.hero.color })

	local count = def.pillars
	local pillars = {}
	local fences = {}
	local folder = Instance.new("Folder")
	folder.Name = "MountainPrison"
	folder.Parent = CombatService.effectsFolder
	local height = def.height
	local function corner(i)
		local angle = (i - 1) / count * math.pi * 2
		return center + Vector3.new(math.cos(angle) * def.radius, 0, math.sin(angle) * def.radius)
	end
	local function removeFence(index)
		local fence = fences[(index - 1) % count + 1]
		if fence then
			fence:Destroy()
			fences[(index - 1) % count + 1] = nil
		end
	end
	for i = 1, count do
		local base = corner(i)
		local pillar = Barriers.createStatic({
			team = ctx.team,
			cframe = CFrame.lookAt(base, center) * CFrame.new(0, height / 2 - 0.5, 0),
			size = Vector3.new(def.pillarWidth, height, def.pillarWidth),
			shape = "Block",
			color = Color3.fromRGB(150, 104, 72),
			material = Enum.Material.Slate,
			health = def.pillarHealth,
			collide = true,
			onBreak = function()
				pillars[i] = nil
				-- Fence i joins pillar i and i+1; fence i-1 joins pillar i-1 and i
				removeFence(i)
				removeFence(i - 1)
				CombatService.effect("Erupt", { position = base, radius = 3, color = ctx.hero.color })
			end,
		})
		pillars[i] = pillar
		CombatService.effect("WallUp", { part = pillar.part, position = base, size = pillar.part.Size, color = ctx.hero.color })
	end
	for i = 1, count do
		local a, b = corner(i), corner(i % count + 1)
		local fence = Instance.new("Part")
		fence.Name = "PrisonFence"
		fence.Anchored = true
		fence.CanCollide = true
		fence.CanQuery = false -- bullets and abilities pass through the gaps
		fence.CanTouch = false
		fence.Transparency = 1
		fence.Size = Vector3.new(1, height, (b - a).Magnitude)
		fence.CFrame = CFrame.lookAt((a + b) / 2, (a + b) / 2 + (b - a).Unit) * CFrame.new(0, height / 2 - 0.5, 0)
		fence.Parent = folder
		fences[i] = fence
	end
	task.delay(def.duration, function()
		for _, pillar in pillars do
			Barriers.remove(pillar)
		end
		folder:Destroy()
	end)
	return true
end

-- Hassad's reaping circles: a circle of the scythe around him, then a short
-- step forward (the client moves him). Press again within the window for the
-- next circle; the third is wider and stronger. The cooldown starts on the first.
handlers.Sweep = function(ctx, def, slot)
	local state = ctx.state
	local chain = {}
	state.sweepChain = chain
	local function circle(circleCtx, stage: number)
		local spec = def.stages[stage]
		local center = circleCtx.root.Position
		for _, enemy in CombatService.enemiesInRadius(circleCtx.team, center, spec.radius) do
			CombatService.damage(circleCtx.player, enemy, spec.damage, { ability = def.arabic, crit = stage == #def.stages })
			local enemyRoot = CombatService.getRoot(enemy)
			if enemyRoot then
				CombatService.effect("Sparks", { position = enemyRoot.Position, color = circleCtx.hero.color })
			end
		end
		CombatService.effect("Area", {
			position = center - Vector3.new(0, 2.6, 0),
			follow = circleCtx.char,
			radius = spec.radius,
			duration = 0.35,
			color = circleCtx.hero.color,
			style = "Reap",
			heavy = stage == #def.stages,
		})
		if stage < #def.stages then
			setRecast(state, slot, function(nextCtx)
				if state.sweepChain == chain and CombatService.isAlive(nextCtx.char) then
					circle(nextCtx, stage + 1)
				end
			end)
		end
	end
	circle(ctx, 1)
	task.delay(def.window, function()
		if state.sweepChain == chain then
			state.sweepChain = nil
			if state.recast[slot] then
				setRecast(state, slot, nil)
			end
		end
	end)
	return true
end

-- Hassad's plunge: he leaps up and hangs in the air (the client holds him there)
-- until he dives with LMB or Q, or by himself after def.float seconds. Where he
-- lands: a stunning blow and a pool of poison.
handlers.Plunge = function(ctx, def, slot)
	local state, life = ctx.state, ctx.state.lifeId
	local plunge = { dived = false }
	state.plunge = plunge
	ctx.char:SetAttribute("PlungeUntil", now() + def.float)
	CombatService.effect("Plunge", { model = ctx.char, phase = "rise", duration = def.float, color = ctx.hero.color })

	local function slam()
		local position = ctx.root.Position
		local ground = groundBelow(position, ctx) or (position - Vector3.new(0, 3, 0))
		CombatService.effect("Anim", { model = ctx.char, style = "Slam" })
		for _, enemy in CombatService.enemiesInRadius(ctx.team, position, def.radius) do
			CombatService.damage(ctx.player, enemy, def.damage, { ability = def.arabic, crit = true })
			StatusService.stun(enemy, def.stun, true)
		end
		CombatService.effect("Plunge", { model = ctx.char, phase = "slam", position = ground, radius = def.radius, color = ctx.hero.color })
		local pool = def.pool
		CombatService.effect("Area", {
			position = ground,
			radius = pool.radius,
			duration = pool.duration,
			color = ctx.hero.poisonColor or ctx.hero.color,
			style = "PoisonPool",
		})
		task.spawn(function()
			local elapsed = 0
			while elapsed < pool.duration do
				task.wait(pool.tick)
				elapsed += pool.tick
				for _, enemy in CombatService.enemiesInRadius(ctx.team, ground + Vector3.new(0, 2.5, 0), pool.radius) do
					CombatService.damage(ctx.player, enemy, pool.damage, { ability = def.arabic, poison = true })
				end
			end
		end)
	end

	local function dive()
		if plunge.dived then
			return
		end
		plunge.dived = true
		setRecast(state, slot, nil)
		ctx.char:SetAttribute("PlungeUntil", 0)
		CombatService.effect("Plunge", { model = ctx.char, phase = "dive", color = ctx.hero.color })
		task.spawn(function()
			-- Wait for the client's dive to reach the ground (or give up after a moment)
			task.wait(0.12)
			local start = now()
			while now() - start < 1.5 and state.lifeId == life and CombatService.isAlive(ctx.char) do
				if isGrounded(ctx) then
					break
				end
				task.wait()
			end
			if state.lifeId == life and CombatService.isAlive(ctx.char) then
				slam()
			end
		end)
	end

	setRecast(state, slot, function()
		dive()
	end)
	-- The client dives by itself when the float ends; this is the fallback
	task.delay(def.float + 0.4, function()
		if state.lifeId == life and state.plunge == plunge then
			dive()
		end
	end)
	return true
end

-- Najma's star shift: she appears beside the ally her orb is healing.
handlers.Blink = function(ctx, def)
	local state = ctx.state
	local target = state.orbTarget
	if not state.orb or not target or target == ctx.char or not CombatService.isAlive(target) then
		return false
	end
	local targetRoot = CombatService.getRoot(target)
	if not targetRoot or (targetRoot.Position - ctx.root.Position).Magnitude > def.range then
		return false
	end
	local from = ctx.root.Position
	-- Land beside the ally on the side she came from (never inside a wall behind them)
	local back = Vector3.new(from.X - targetRoot.Position.X, 0, from.Z - targetRoot.Position.Z)
	back = if back.Magnitude > 0.1 then back.Unit else -flatLook(targetRoot)
	local behind = targetRoot.Position + back * 3 + Vector3.new(0, 0.5, 0)
	local look = flatLook(ctx.root)
	ctx.char:PivotTo(CFrame.lookAt(behind, behind + look))
	CombatService.effect("Lightning", { from = from, to = behind, color = ctx.hero.color })
	CombatService.effect("Sparks", { position = from, color = ctx.hero.color })
	CombatService.effect("Sparks", { position = behind, color = ctx.hero.color })
	return true
end

-- Najma's constellation: her orb splits and extra orbs fly to the most hurt allies.
handlers.Constellation = function(ctx, def)
	local state = ctx.state
	local candidates = {}
	for _, ally in CombatService.alliesOf(ctx.team) do
		local humanoid = CombatService.getHumanoid(ally)
		local root = CombatService.getRoot(ally)
		if humanoid and root and ally ~= state.orbTarget and CombatService.isAlive(ally)
			and (root.Position - ctx.root.Position).Magnitude <= def.range then
			table.insert(candidates, { model = ally, fraction = humanoid.Health / humanoid.MaxHealth })
		end
	end
	table.sort(candidates, function(a, b)
		return a.fraction < b.fraction
	end)
	local endTime = now() + def.duration
	for i = 1, math.min(def.orbs, #candidates) do
		local orb = makeOrbPart(state, "NajmaStar")
		orb.Size = Vector3.new(1.1, 1.1, 1.1)
		orb.CFrame = CFrame.new(if state.orb then state.orb.Position else ctx.root.Position + Vector3.new(0, 3, 0))
		orb.Parent = CombatService.effectsFolder
		table.insert(state.extraOrbs, { part = orb, target = candidates[i].model, endTime = endTime, heal = def.healPerSecond })
	end
	CombatService.effect("Area", { position = ctx.root.Position, follow = ctx.char, radius = 8, duration = 0.8, color = ctx.hero.color, style = "Burst" })
	return true
end

holdHandlers.Shield = {
	begin = function(ctx, def, slot)
		return raiseShield(ctx.state, def, slot)
	end,
	finish = function(state)
		lowerShield(state)
	end,
}

holdHandlers.Scope = {
	begin = function(ctx, def)
		ctx.state.scopeStart = now()
		StatusService.setSpeedMod(ctx.char, "Scope", def.speedMult)
		ctx.player:SetAttribute("Scoped", true)
		return true
	end,
	finish = function(state)
		state.scopeStart = nil
		if state.player.Character then
			StatusService.setSpeedMod(state.player.Character, "Scope", nil)
		end
		state.player:SetAttribute("Scoped", false)
	end,
}

---------------------------------------------------------------------------
-- Ammo
---------------------------------------------------------------------------

local function startReload(state)
	local primary = state.hero and state.hero.abilities.Primary
	if not primary or not primary.ammo or state.reloading or state.ammo == primary.ammo then
		return
	end
	state.reloading = true
	state.player:SetAttribute("Reloading", true)
	local life = state.lifeId
	task.delay(primary.reloadTime or 1.5, function()
		if state.lifeId ~= life then
			return
		end
		state.ammo = primary.ammo
		state.reloading = false
		state.player:SetAttribute("Ammo", state.ammo)
		state.player:SetAttribute("Reloading", false)
	end)
end

---------------------------------------------------------------------------
-- Input from clients
---------------------------------------------------------------------------

local function endHold(state, slot: string, origin, direction)
	if not state.holding[slot] then
		return
	end
	local def = state.holding[slot]
	state.holding[slot] = nil
	if def.anim and state.player.Character then
		CombatService.effect("AnimHold", { model = state.player.Character, style = def.anim, on = false })
	end
	local hold = holdHandlers[def.type]
	if hold and hold.finish then
		local ok, err = pcall(hold.finish, state, def, slot, origin, direction)
		if not ok then
			warn("[KAFU] ability error:", def.name, err)
		end
	end
end

local function onUseAbility(player: Player, slot, phase, origin, direction, extra)
	if typeof(extra) ~= "table" then
		extra = nil
	end
	if typeof(slot) ~= "string" or not VALID_SLOTS[slot] then
		return
	end
	if phase ~= "begin" and phase ~= "end" and phase ~= "update" then
		return
	end
	local state = PlayerState.get(player)
	if not state or not state.hero then
		return
	end
	local character = player.Character
	if not CombatService.isAlive(character) then
		return
	end

	if phase == "end" then
		endHold(state, slot, origin, direction)
		return
	end
	if StatusService.isStunned(character) then
		return
	end

	if slot == "Reload" then
		startReload(state)
		return
	end

	local def = getAbility(state, slot)
	if not def then
		return
	end
	if slot ~= "Mobility" and now() < (state.shadeUntil or 0) then
		-- Barq's shade cannot attack
		sendState(state, slot)
		return
	end

	-- A second press while something from this slot is still out (wall, brace)
	local recast = state.recast and state.recast[slot]
	if recast and phase == "begin" then
		setRecast(state, slot, nil)
		local ok, err = pcall(recast, makeContext(state, origin, direction))
		if not ok then
			warn("[KAFU] ability error:", def.name, err)
		end
		return
	end

	if def.input == "hold" then
		local hold = holdHandlers[def.type]
		if not hold then
			return
		end
		local ctx = makeContext(state, origin, direction)
		if phase == "update" then
			if state.holding[slot] and hold.update then
				hold.update(ctx, def, slot)
			end
			return
		end
		if state.holding[slot] or not isReady(state, slot, def) then
			return
		end
		if hold.begin(ctx, def, slot) then
			state.holding[slot] = def
			if def.anim then
				CombatService.effect("AnimHold", { model = character, style = def.anim, on = true })
			end
		end
		return
	end

	if phase ~= "begin" then
		return
	end

	if slot == "Ultimate" then
		if state.ult < 100 then
			return
		end
	elseif not isReady(state, slot, def) then
		return
	end

	if def.ammo then
		if state.reloading then
			return
		end
		if (state.ammo or 0) <= 0 then
			startReload(state)
			return
		end
	end

	local handler = handlers[def.type]
	if not handler then
		warn("[KAFU] no handler for ability type", def.type)
		return
	end

	if slot ~= "Mobility" and now() < (state.vanishUntil or 0) then
		-- Siraj's vanishing ends with any attack
		endVanish(state)
	end

	local ctx = makeContext(state, origin, direction)
	local ok, result = pcall(handler, ctx, def, slot, extra)
	if not ok then
		warn("[KAFU] ability error:", def.name, result)
		return
	end
	if result == false then
		-- Nothing happened (no target, out of range): tell the client, so it
		-- drops the cooldown it predicted and the slot can be pressed again
		sendState(state, slot)
		return
	end

	if def.anim and not ANIM_SENT_ELSEWHERE[def.type] then
		CombatService.effect("Anim", { model = character, style = def.anim })
	end

	if slot == "Ultimate" then
		state.ult = 0
		player:SetAttribute("Ult", 0)
		CombatService.effect("Announce", { team = ctx.team, text = def.arabic, hero = state.hero.arabic })
		CombatService.effect("UltCast", { model = character, color = state.hero.color })
	else
		consume(state, slot, def)
	end

	if def.ammo and now() >= (state.braceUntil or 0) then
		state.ammo -= 1
		player:SetAttribute("Ammo", state.ammo)
		if state.ammo <= 0 then
			startReload(state)
		end
	end
end

---------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------

-- Removes everything an ability left in the world (shield, orb, traps).
function AbilityService.cleanup(state)
	if state.player.Character then
		MeleeSweep.cancelFor(state.player.Character)
	end
	for slot in state.holding do
		endHold(state, slot)
	end
	state.holding = {}
	lowerShield(state)
	clearDeployables(state)
	if state.orb then
		state.orb:Destroy()
		state.orb = nil
	end
	for _, extra in state.extraOrbs or {} do
		extra.part:Destroy()
	end
	state.extraOrbs = {}
	for slot in state.recast or {} do
		state.player:SetAttribute("Recast" .. slot, false)
	end
	state.recast = {}
	state.orbTarget = nil
	state.scopeStart = nil
end

-- Called after a hero's character spawns.
function AbilityService.onSpawn(state)
	AbilityService.cleanup(state)
	local hero = state.hero
	local player = state.player
	state.cooldowns = {}
	state.charges = {}
	state.chargeTimers = {}
	state.combo = 0
	state.fireRateMult = 1
	state.fireRateUntil = 0
	state.reloading = false
	state.mode = hero.defaultMode
	state.shieldBrokenUntil = 0
	state.shieldLastDamage = 0
	state.storedDamage = 0
	state.braceUntil = 0
	state.eyeUntil = 0
	state.rageUntil = 0
	state.shadeUntil = 0
	state.vanishUntil = 0
	state.stepUntil = 0
	state.sweepChain = nil
	state.plunge = nil
	state.throwStep = 0
	state.counterArmed = false
	state.spinStart = nil
	state.lastShot = 0

	local shield = shieldDefinition(state)
	state.shieldHealth = if shield then shield.health else nil

	local primary = hero.abilities.Primary
	state.ammo = primary.ammo

	player:SetAttribute("Mode", state.mode or "")
	player:SetAttribute("Ammo", state.ammo or -1)
	player:SetAttribute("MaxAmmo", primary.ammo or -1)
	player:SetAttribute("Reloading", false)
	player:SetAttribute("Scoped", false)
	player:SetAttribute("ShieldUp", false)
	player:SetAttribute("ShieldHealth", if shield then shield.health else -1)
	player:SetAttribute("ShieldMax", if shield then shield.health else -1)
	player:SetAttribute("FireRateMult", 1)
	player:SetAttribute("FireRateUntil", 0)
	player:SetAttribute("OrbTarget", "")
	player:SetAttribute("StoredDamage", 0)
	player:SetAttribute("BraceUntil", 0)
	player:SetAttribute("EyeUntil", 0)
	player:SetAttribute("Ult", math.floor(state.ult))

	if hero.weapon == "Orb" then
		createOrb(state)
	end
	AbilityService.sendAll(state)
end

function AbilityService.start()
	Projectiles.start()
	UseAbility.OnServerEvent:Connect(onUseAbility)

	-- Perfect parry (Barq): next hit x2 and a dash charge back
	CombatService.onParry(function(target)
		local owner = game:GetService("Players"):GetPlayerFromCharacter(target)
		local state = PlayerState.get(owner)
		if not state or not state.parryDef then
			return
		end
		local parry = state.parryDef
		if parry.counter then
			-- Barq's guard was hit: the counter wave goes out when the guard ends
			if not state.counterArmed then
				state.counterArmed = true
				CombatService.effect("PerfectParry", { model = target, color = state.hero.color })
			end
			return
		end
		state.empoweredUntil = now() + parry.window
		state.empoweredMult = parry.mult
		local refundDef = getAbility(state, parry.refundSlot)
		if refundDef and refundDef.charges then
			state.charges[parry.refundSlot] = math.min(refundDef.charges, (state.charges[parry.refundSlot] or 0) + 1)
			sendState(state, parry.refundSlot)
		end
		CombatService.effect("PerfectParry", { model = target, color = state.hero.color })
	end)

	-- Dash charges come back after a kill (Barq)
	CombatService.onKill(function(killer)
		local state = PlayerState.get(killer)
		if not state or not state.hero then
			return
		end
		for slot, def in state.hero.abilities do
			if def.resetOnKill and def.charges then
				state.charges[slot] = def.charges
				state.chargeTimers[slot] = nil
				sendState(state, slot)
			end
		end
	end)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		-- Every frame: move orbs smoothly; the constellation's extra orbs heal as they go
		for _, state in PlayerState.all() do
			if state.orb then
				updateOrb(state, dt)
			end
			local extras = state.extraOrbs
			if extras and #extras > 0 then
				local t = now()
				for i = #extras, 1, -1 do
					local extra = extras[i]
					local targetRoot = CombatService.getRoot(extra.target)
					if t >= extra.endTime or not targetRoot or not CombatService.isAlive(extra.target) then
						extra.part:Destroy()
						table.remove(extras, i)
					else
						local goal = targetRoot.Position + Vector3.new(0, 4 + math.sin(os.clock() * 3 + i) * 0.3, 0)
						extra.part.CFrame = CFrame.new(extra.part.Position:Lerp(goal, math.clamp(dt * 8, 0, 1)))
						CombatService.heal(state.player, extra.target, extra.heal * dt)
					end
				end
			end
		end

		accumulator += dt
		if accumulator < 0.1 then
			return
		end
		local step = accumulator
		accumulator = 0

		for _, state in PlayerState.all() do
			local character = state.player.Character
			if state.hero and CombatService.isAlive(character) then
				-- Passive ult charge
				CombatService.addUlt(state.player, Config.PassiveUltPerSecond * step)

				-- Charges coming back
				for _, slot in Heroes.Slots do
					local def = getAbility(state, slot)
					if def and def.charges and rechargeCharges(state, slot, def) then
						sendState(state, slot)
					end
				end

				-- Shield regeneration
				local shield = shieldDefinition(state)
				if shield and not state.barrier and state.shieldHealth and state.shieldHealth < shield.health then
					local t = now()
					if t >= state.shieldBrokenUntil and t - state.shieldLastDamage >= shield.regenDelay then
						state.shieldHealth = math.min(shield.health, state.shieldHealth + shield.regen * step)
						state.player:SetAttribute("ShieldHealth", math.floor(state.shieldHealth))
					end
				end

				-- Orb healing
				local orbTarget = state.orbTarget
				if state.orb and orbTarget and CombatService.isAlive(orbTarget) then
					local def = state.hero.abilities.Primary
					local mult = if orbTarget == character then def.selfMult or 1 else 1
					CombatService.heal(state.player, orbTarget, def.healPerSecond * mult * step, {
						noCredit = orbTarget == character,
					})
				end
			end
		end
	end)
end

return AbilityService
