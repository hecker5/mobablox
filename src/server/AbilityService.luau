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

local function groundBelow(position: Vector3, ctx): Vector3?
	local hit = CombatService.raycast(position, Vector3.new(0, -60, 0), ctx.team, { ctx.char }, true)
	if hit and hit.kind == "world" then
		return hit.position
	end
	return nil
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
		onDamage = function(barrier)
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
				sendState(state, "Primary")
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
-- Beam (Siraj)
---------------------------------------------------------------------------

local function stopBeam(state)
	if state.beam then
		CombatService.effect("Beam", { owner = state.player.Character, on = false })
		state.beam = nil
	end
end

local function startBeam(ctx, def): boolean
	local target = CombatService.findInCrosshair(ctx.team, ctx.shotStart, ctx.dir, def.range, true, 15, ctx.char)
	if not target then
		return false
	end
	ctx.state.beam = { target = target, def = def, lastSeen = now() }
	CombatService.effect("Beam", { owner = ctx.char, target = target, on = true, color = ctx.hero.color })
	return true
end

---------------------------------------------------------------------------
-- Orb (Najma)
---------------------------------------------------------------------------

local function createOrb(state)
	local orb = Instance.new("Part")
	orb.Name = "NajmaOrb"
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
	local character = state.player.Character
	local root = CombatService.getRoot(character)
	if root then
		orb.CFrame = root.CFrame * CFrame.new(1.8, 2.2, 0.5)
	end
	orb:SetAttribute("Owner", state.player.Name)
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
			end,
		})
		CombatService.effect("WallUp", { part = barrier.part, position = ground, size = size, color = ctx.hero.color })
	end
	function deployable.destroy()
		deployable.alive = false
		Barriers.remove(barrier)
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

	if def.kind == "HealZone" then
		newPart({
			Name = "Pole",
			Size = Vector3.new(0.4, 5, 0.4),
			CFrame = CFrame.new(ground + Vector3.new(0, 2.5, 0)),
			Material = Enum.Material.Wood,
			Color = Color3.fromRGB(105, 70, 40),
		}).Parent = model
		local lamp = newPart({
			Name = "Lamp",
			Size = Vector3.new(1.3, 1.6, 1.3),
			CFrame = CFrame.new(ground + Vector3.new(0, 5.6, 0)),
			Material = Enum.Material.Neon,
			Color = color,
		})
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = def.radius * 1.6
		light.Brightness = 3
		light.Parent = lamp
		lamp.Parent = model
		newPart({
			Name = "Ring",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.15, def.radius * 2, def.radius * 2),
			CFrame = flat + Vector3.new(0, 0.1, 0),
			Material = Enum.Material.Neon,
			Color = color,
			Transparency = 0.75,
		}).Parent = model
	else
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
			if def.kind == "HealZone" then
				for _, ally in CombatService.alliesInRadius(team, ground, def.radius) do
					CombatService.heal(player, ally, def.healPerSecond * 0.25)
				end
				task.wait(0.25)
			else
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
						CombatService.damage(player, enemy, 30, { ability = def.arabic })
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
			if def.knockback then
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

handlers.Melee = function(ctx, def, _, extra)
	if def.visual ~= "Flame" then
		return weaponSwing(ctx, def, extra)
	end
	-- Siraj's flame: a short cone in front (no blade to follow)
	ctx.state.lastMelee = now()
	local origin = ctx.head.Position
	local hits = {}
	for _, target in CombatService.enemiesInCone(ctx.team, origin, ctx.dir, def.range, def.arc, { ctx.char }) do
		CombatService.damage(ctx.player, target, def.damage, { ability = def.arabic })
		local targetRoot = CombatService.getRoot(target)
		if targetRoot then
			table.insert(hits, targetRoot.Position)
		end
	end
	-- The flame also hits an enemy barrier in front
	local hit = CombatService.raycast(origin, ctx.dir * def.range, ctx.team, { ctx.char })
	if hit and hit.kind == "barrier" then
		Barriers.damage(hit.part, def.damage, hit.position)
	end
	CombatService.effect("Swing", {
		model = ctx.char,
		style = def.swing or "Thrust",
		visual = def.visual,
		origin = origin,
		direction = ctx.dir,
		range = def.range,
		arc = def.arc,
		color = ctx.hero.color,
		hits = hits,
	})
	return true
end

handlers.Hitscan = function(ctx, def)
	local state = ctx.state
	local mult = 1
	if def.scopeScaling then
		local scaling = def.scopeScaling
		if state.scopeStart then
			mult = Combat.chargeMult(now() - state.scopeStart, scaling.chargeTime, scaling.minMult, scaling.maxMult)
			state.scopeStart = now() -- charge restarts after every scoped shot
		else
			mult = scaling.unscopedMult
		end
	end

	for _ = 1, def.pellets or 1 do
		local dir = applySpread(ctx.dir, def.spread or 0)
		local hit = CombatService.raycast(ctx.shotStart, dir * def.range, ctx.team, { ctx.char })
		local endPos = if hit then hit.position else ctx.shotStart + dir * def.range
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
		StatusService.pullTo(model, ctx.root.Position, def.pull)
	end
	if def.knockback then
		StatusService.knockbackFrom(model, position - direction * 3, def.knockback, 15)
	end
end

handlers.Projectile = function(ctx, def)
	local origin = ctx.muzzle
	if def.fromOrb and ctx.state.orb then
		origin = ctx.state.orb.Position
	end
	local baseDirection = directionFrom(ctx, origin, def.range)
	local launchSounds = {
		Rocket = "Rocket",
		Spear = "Throw",
		Scythe = "Throw",
		Wave = "Heavy",
		Star = "Magic",
		Bolt = "Magic",
		Arrow = "Bow",
		Water = "Water",
	}
	CombatService.effect("Launch", {
		position = origin,
		color = ctx.hero.color,
		sound = launchSounds[def.visual or ""] or "Throw",
		model = ctx.char,
		anim = def.anim,
	})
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
			hitAllies = def.healAllies ~= nil,
			onHitAlly = if def.healAllies
				then function(model, position)
					CombatService.heal(ctx.player, model, def.healAllies)
					CombatService.effect("HealHit", { position = position, color = ctx.hero.color })
				end
				else nil,
			speed = def.speed,
			range = def.range,
			hitRadius = def.hitRadius,
			visual = def.visual,
			color = ctx.hero.color,
			pierce = def.pierce,
			damage = def.damage,
			chainOwner = if def.chain then ctx.char else nil,
			explodeAtEnd = def.splashRadius ~= nil,
			ignore = { ctx.char },
			onHitUnit = function(model, position)
				applyHitEffects(ctx, def, model, position, direction)
			end,
			onImpact = function(position, directModel)
				if def.splashRadius then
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
	return true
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
				StatusService.stun(enemy, def.endBurst.stun or 0.8)
			end
			CombatService.effect("Erupt", { position = position - Vector3.new(0, 2.6, 0), radius = def.endBurst.radius, color = ctx.hero.color })
		end)
	end
	if def.damage or def.knockback or def.stun then
		local state, life = ctx.state, ctx.state.lifeId
		task.spawn(function()
			local hitSet = {}
			local endTime = now() + def.duration + 0.2
			while now() < endTime and state.lifeId == life and CombatService.isAlive(ctx.char) do
				for _, enemy in CombatService.enemiesInRadius(ctx.team, ctx.root.Position, def.hitRadius or 4.5) do
					if not hitSet[enemy] then
						hitSet[enemy] = true
						if def.damage then
							CombatService.damage(ctx.player, enemy, def.damage, { ability = def.arabic })
							local enemyRoot = CombatService.getRoot(enemy)
							if enemyRoot then
								CombatService.effect("Sparks", { position = enemyRoot.Position, color = ctx.hero.color })
							end
						end
						if def.knockback then
							StatusService.impulse(enemy, flatLook(ctx.root) * def.knockback + Vector3.new(0, 18, 0))
						end
						if def.stun then
							StatusService.stun(enemy, def.stun)
						end
					end
				end
				task.wait()
			end
		end)
	end
	CombatService.effect("Dash", { model = ctx.char, duration = def.duration, color = ctx.hero.color })
	if def.damage then
		-- Damaging dashes also swing the weapon (Barq's piercing dash, Tuwaiq's shield charge)
		CombatService.effect("Swing", {
			model = ctx.char,
			style = if ctx.hero.weapon == "SpearShield" then "Bash" else "Stab",
			color = ctx.hero.color,
		})
	end
	return true
end

handlers.Leap = function(ctx, def)
	local state, life = ctx.state, ctx.state.lifeId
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
			StatusService.knockbackFrom(enemy, position, 30, 25)
		end
		CombatService.effect("Shockwave", {
			position = position - Vector3.new(0, 2.5, 0),
			radius = def.radius,
			color = ctx.hero.color,
		})
	end)
	return true
end

-- Hover and Glide are pure movement: the client moves, the server just tracks the cooldown.
handlers.Hover = function(ctx, def)
	CombatService.effect("Float", { model = ctx.char, duration = def.duration, color = ctx.hero.color, kind = "Hover" })
	return true
end
handlers.Glide = function(ctx, def)
	CombatService.effect("Float", { model = ctx.char, duration = def.duration, color = ctx.hero.color, kind = "Glide" })
	return true
end

handlers.ModeSwitch = function(ctx, def, slot)
	local state = ctx.state
	local nextMode = if state.mode == def.modes[1] then def.modes[2] else def.modes[1]
	if nextMode == def.shieldMode then
		if not raiseShield(state, def.shield, slot) then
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
	sendState(state, "Primary")
	return true
end

handlers.AreaEffect = function(ctx, def)
	local state, life = ctx.state, ctx.state.lifeId
	local getCenter
	if def.at == "aim" then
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
				StatusService.stun(enemy, def.stun)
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
		follow = if def.at == "self" then ctx.char else nil,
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
		while elapsed < duration and (def.at == "aim" or (state.lifeId == life and CombatService.isAlive(ctx.char))) do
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
	table.insert(list, createDeployable(ctx, def, ground))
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
		end
		if def.ccImmune then
			StatusService.ccImmune(target, def.duration)
		end
		if effect ~= "Reveal" and effect ~= "Mark" then
			CombatService.effect("Buff", { model = target, color = ctx.hero.color, duration = def.duration, kind = effect })
		end
	end
	if def.effect == "Reveal" then
		CombatService.effect("Reveal", { team = ctx.team, duration = def.duration })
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

holdHandlers.Shield = {
	begin = function(ctx, def, slot)
		return raiseShield(ctx.state, def, slot)
	end,
	finish = function(state)
		lowerShield(state)
	end,
}

holdHandlers.Beam = {
	begin = function(ctx, def)
		startBeam(ctx, def)
		return true -- keep "holding" even without a target, so aiming at an ally later locks on
	end,
	update = function(ctx, def)
		if not ctx.state.beam then
			startBeam(ctx, def)
		end
	end,
	finish = function(state)
		stopBeam(state)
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

local function endHold(state, slot: string)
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
		hold.finish(state, def, slot)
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
		endHold(state, slot)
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

	local ctx = makeContext(state, origin, direction)
	local ok, result = pcall(handler, ctx, def, slot, extra)
	if not ok then
		warn("[KAFU] ability error:", def.name, result)
		return
	end
	if result == false then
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

	if def.ammo then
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

-- Removes everything an ability left in the world (shield, beam, orb, traps).
function AbilityService.cleanup(state)
	if state.player.Character then
		MeleeSweep.cancelFor(state.player.Character)
	end
	for slot in state.holding do
		endHold(state, slot)
	end
	state.holding = {}
	lowerShield(state)
	stopBeam(state)
	clearDeployables(state)
	if state.orb then
		state.orb:Destroy()
		state.orb = nil
	end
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
		-- Every frame: move orbs smoothly
		for _, state in PlayerState.all() do
			if state.orb then
				updateOrb(state, dt)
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

				-- Heal beam
				local beam = state.beam
				if beam then
					local target = beam.target
					local root = CombatService.getRoot(character)
					local targetRoot = CombatService.getRoot(target)
					local team = CombatService.teamOfPlayer(state.player)
					local valid = CombatService.isAlive(target)
						and targetRoot ~= nil
						and (targetRoot.Position - root.Position).Magnitude <= beam.def.range * 1.25
					if valid and CombatService.hasLineOfSight(root.Position, target, team, { character }) then
						beam.lastSeen = now()
					end
					if not valid or now() - beam.lastSeen > 0.6 then
						stopBeam(state)
					else
						CombatService.heal(state.player, target, beam.def.healPerSecond * step)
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
