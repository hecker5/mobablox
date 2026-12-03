-- Status effects: stun, slow, knockback/pull, reveal, mark, damage reduction,
-- overshield, invulnerability, heal over time, and movement speed.
--
-- Timed statuses are stored as attributes on the character model using server
-- time ("...Until"), so clients can read them for UI and visuals.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local CombatService = require(script.Parent.CombatService)

local StatusService = {}

local ImpulseRemote = Remotes.get("Impulse")

local speedMods = setmetatable({}, { __mode = "k" }) -- [model] = { [key] = mult }
local hots = {} -- heal over time entries

local now = CombatService.now

local function extendUntil(model: Model, attribute: string, duration: number)
	local untilTime = now() + duration
	if (model:GetAttribute(attribute) or 0) < untilTime then
		model:SetAttribute(attribute, untilTime)
	end
end

local function isActive(model: Model, attribute: string): boolean
	return (model:GetAttribute(attribute) or 0) > now()
end

function StatusService.isStunned(model: Model?): boolean
	return model ~= nil and isActive(model, "StunnedUntil")
end

function StatusService.recompute(model: Model)
	local humanoid = CombatService.getHumanoid(model)
	if not humanoid or not model.Parent then
		return
	end
	local base = model:GetAttribute("BaseSpeed") or 16
	local mult = 1
	local mods = speedMods[model]
	if mods then
		for _, value in mods do
			mult *= value
		end
	end
	if isActive(model, "SlowUntil") then
		mult *= model:GetAttribute("SlowMult") or 1
	end
	if StatusService.isStunned(model) then
		humanoid.WalkSpeed = 0
		humanoid.JumpHeight = 0
	else
		humanoid.WalkSpeed = base * mult
		humanoid.JumpHeight = model:GetAttribute("BaseJump") or 7.2
	end
end

local function recomputeAfter(model: Model, delay: number)
	task.delay(delay + 0.05, function()
		if model.Parent then
			StatusService.recompute(model)
		end
	end)
end

function StatusService.setSpeedMod(model: Model, key: string, mult: number?)
	local mods = speedMods[model]
	if not mods then
		mods = {}
		speedMods[model] = mods
	end
	mods[key] = mult
	StatusService.recompute(model)
end

function StatusService.clear(model: Model)
	speedMods[model] = nil
	for _, attribute in {
		"StunnedUntil",
		"StunImmuneUntil",
		"SlowUntil",
		"RevealedUntil",
		"MarkedUntil",
		"DRUntil",
		"OvershieldUntil",
		"InvulnerableUntil",
		"CCImmuneUntil",
		"ImmortalUntil",
		"RageUntil",
		"PowerUntil",
		"VanishUntil",
	} do
		model:SetAttribute(attribute, nil)
	end
	model:SetAttribute("Overshield", 0)
	for i = #hots, 1, -1 do
		if hots[i].target == model then
			table.remove(hots, i)
		end
	end
end

local function immuneToCC(model: Model): boolean
	return isActive(model, "InvulnerableUntil") or isActive(model, "CCImmuneUntil")
end

-- Longest stun one ability may cause; ultimates may stun a little longer.
-- After a stun ends the unit cannot be stunned again for STUN_IMMUNITY seconds,
-- so stuns from several heroes never chain into a lock.
local MAX_STUN = 0.8
local MAX_ULT_STUN = 1.5
local STUN_IMMUNITY = 2

function StatusService.stun(model: Model, duration: number, fromUltimate: boolean?): boolean
	if immuneToCC(model) or isActive(model, "StunImmuneUntil") then
		return false
	end
	duration = math.min(duration, if fromUltimate then MAX_ULT_STUN else MAX_STUN)
	extendUntil(model, "StunnedUntil", duration)
	model:SetAttribute("StunImmuneUntil", now() + duration + STUN_IMMUNITY)
	StatusService.recompute(model)
	recomputeAfter(model, duration)
	CombatService.effect("Status", { model = model, kind = "Stun", duration = duration })
	return true
end

-- Knock-up: throws the unit straight up and keeps it from acting while it flies.
-- Counts as a stun (same cap and the same re-stun immunity).
function StatusService.launch(model: Model, duration: number): boolean
	if not StatusService.stun(model, duration) then
		return false
	end
	local airTime = math.min(duration, MAX_STUN)
	StatusService.impulse(model, Vector3.new(0, workspace.Gravity * airTime / 2, 0))
	return true
end

function StatusService.slow(model: Model, mult: number, duration: number)
	if immuneToCC(model) then
		return
	end
	model:SetAttribute("SlowMult", mult)
	extendUntil(model, "SlowUntil", duration)
	StatusService.recompute(model)
	recomputeAfter(model, duration)
end

function StatusService.reveal(model: Model, duration: number)
	extendUntil(model, "RevealedUntil", duration)
end

function StatusService.mark(model: Model, value: number, duration: number)
	model:SetAttribute("MarkedValue", value)
	extendUntil(model, "MarkedUntil", duration)
	CombatService.effect("Status", { model = model, kind = "Mark", duration = duration })
end

function StatusService.damageReduction(model: Model, value: number, duration: number)
	if isActive(model, "DRUntil") then
		value = math.max(value, model:GetAttribute("DRValue") or 0)
	end
	model:SetAttribute("DRValue", value)
	extendUntil(model, "DRUntil", duration)
end

function StatusService.overshield(model: Model, amount: number, duration: number)
	model:SetAttribute("Overshield", amount)
	model:SetAttribute("OvershieldUntil", now() + duration)
end

function StatusService.ccImmune(model: Model, duration: number)
	extendUntil(model, "CCImmuneUntil", duration)
end

function StatusService.immortal(model: Model, duration: number)
	extendUntil(model, "ImmortalUntil", duration)
end

-- Removes stun, slow and mark (Ghaith's cleanse)
function StatusService.cleanse(model: Model)
	model:SetAttribute("StunnedUntil", nil)
	model:SetAttribute("SlowUntil", nil)
	model:SetAttribute("MarkedUntil", nil)
	StatusService.recompute(model)
end

function StatusService.invulnerable(model: Model, duration: number)
	extendUntil(model, "InvulnerableUntil", duration)
end

-- Applies a velocity to a unit. Player characters are simulated by their own
-- client, so the client is asked to apply it.
function StatusService.impulse(model: Model, velocity: Vector3)
	if immuneToCC(model) then
		return
	end
	local player = Players:GetPlayerFromCharacter(model)
	if player then
		ImpulseRemote:FireClient(player, velocity)
		return
	end
	local root = CombatService.getRoot(model)
	if not root or root.Anchored then
		return
	end
	-- Training dummies: the humanoid's ground controller cancels a plain velocity
	-- change at once, so drive the same arc a player would fly with a strong
	-- LinearVelocity for the time it would spend in the air.
	local attachment = root:FindFirstChild("RootAttachment") or Instance.new("Attachment")
	if not attachment.Parent then
		attachment.Name = "RootAttachment"
		attachment.Parent = root
	end
	local old = root:FindFirstChild("KafuImpulse")
	if old then
		old:Destroy()
	end
	local gravity = workspace.Gravity
	local duration = math.clamp(2 * math.max(velocity.Y, 0) / gravity, 0.15, 0.6)
	local force = Instance.new("LinearVelocity")
	force.Name = "KafuImpulse"
	force.Attachment0 = attachment
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	force.VectorVelocity = velocity
	force.MaxForce = 2e5
	force.Parent = root
	local started = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local t = os.clock() - started
		if t >= duration or not force.Parent or not root.Parent then
			connection:Disconnect()
			force:Destroy()
			return
		end
		force.VectorVelocity = velocity - Vector3.new(0, gravity * t, 0)
	end)
end

function StatusService.knockbackFrom(model: Model, fromPos: Vector3, power: number, up: number?)
	local root = CombatService.getRoot(model)
	if not root then
		return
	end
	local flat = Vector3.new(root.Position.X - fromPos.X, 0, root.Position.Z - fromPos.Z)
	local direction = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	StatusService.impulse(model, direction * power + Vector3.new(0, up or 15, 0))
end

-- A short horizontal slide (0.12 s). Players get it through their client.
local function slide(model: Model, root: BasePart, velocity: Vector3)
	local player = Players:GetPlayerFromCharacter(model)
	if player then
		ImpulseRemote:FireClient(player, velocity, "shove")
		return
	end
	if root.Anchored then
		return
	end
	local attachment = root:FindFirstChild("RootAttachment") or Instance.new("Attachment")
	if not attachment.Parent then
		attachment.Name = "RootAttachment"
		attachment.Parent = root
	end
	local old = root:FindFirstChild("KafuShove")
	if old then
		old:Destroy()
	end
	local force = Instance.new("LinearVelocity")
	force.Name = "KafuShove"
	force.Attachment0 = attachment
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	force.PrimaryTangentAxis = Vector3.xAxis
	force.SecondaryTangentAxis = Vector3.zAxis
	force.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
	force.MaxForce = 2e5
	force.Parent = root
	task.delay(0.12, function()
		force:Destroy()
	end)
end

-- A small push away from a melee hit (no jump, no stun): a short horizontal
-- slide so the victim visibly reacts. Players get it through their client.
function StatusService.shove(model: Model, fromPos: Vector3, speed: number)
	local root = CombatService.getRoot(model)
	if not root or speed <= 0 or immuneToCC(model) then
		return
	end
	local flat = Vector3.new(root.Position.X - fromPos.X, 0, root.Position.Z - fromPos.Z)
	local direction = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	slide(model, root, direction * speed)
end

-- Drags a unit a little toward a point (Siraj's vortex calls this every tick).
function StatusService.drag(model: Model, toPos: Vector3, speed: number)
	local root = CombatService.getRoot(model)
	if not root or speed <= 0 or immuneToCC(model) then
		return
	end
	local flat = Vector3.new(toPos.X - root.Position.X, 0, toPos.Z - root.Position.Z)
	if flat.Magnitude < 0.5 then
		return
	end
	slide(model, root, flat.Unit * math.min(speed, flat.Magnitude / 0.12))
end

-- Pulls a unit so it lands at toPos (in front of the puller). The arc is
-- short and flat: the horizontal speed covers the whole distance in the time
-- the unit spends in the air.
function StatusService.pullTo(model: Model, toPos: Vector3, maxSpeed: number)
	local root = CombatService.getRoot(model)
	if not root then
		return
	end
	local offset = toPos - root.Position
	local flat = Vector3.new(offset.X, 0, offset.Z)
	if flat.Magnitude < 1 then
		return
	end
	local up = 22
	local airTime = 2 * up / workspace.Gravity
	local speed = math.min(maxSpeed, flat.Magnitude / airTime)
	StatusService.impulse(model, flat.Unit * speed + Vector3.new(0, up, 0))
end

-- Poison (Hassad): many small hits close together. Hitting a poisoned target
-- again starts its poison over instead of stacking a second one.
local poisons = setmetatable({}, { __mode = "k" }) -- [model] = { [attacker] = token }
function StatusService.poison(model: Model, attacker: Player?, spec, abilityName: string?)
	local byAttacker = poisons[model]
	if not byAttacker then
		byAttacker = {}
		poisons[model] = byAttacker
	end
	local key = attacker or "world"
	local token = {}
	byAttacker[key] = token
	CombatService.effect("Status", { model = model, kind = "Poison", duration = spec.ticks * spec.interval })
	task.spawn(function()
		for _ = 1, spec.ticks do
			task.wait(spec.interval)
			if byAttacker[key] ~= token or not CombatService.isAlive(model) then
				return
			end
			CombatService.damage(attacker, model, spec.damage, { ability = abilityName, poison = true })
		end
		if byAttacker[key] == token then
			byAttacker[key] = nil
		end
	end)
end

-- Siraj's light marks: each orb hit adds one (up to max) for this attacker.
-- The count is shown on the enemy (attribute LightMarks) and fades after a while.
local lightMarks = setmetatable({}, { __mode = "k" }) -- [model] = { [attacker] = { count, token } }
local function showMarks(model: Model)
	local best = 0
	for _, entry in lightMarks[model] or {} do
		best = math.max(best, entry.count)
	end
	model:SetAttribute("LightMarks", if best > 0 then best else nil)
end

function StatusService.addLightMark(model: Model, attacker: Player, max: number, duration: number)
	local byAttacker = lightMarks[model]
	if not byAttacker then
		byAttacker = {}
		lightMarks[model] = byAttacker
	end
	local entry = byAttacker[attacker] or { count = 0 }
	entry.count = math.min(max, entry.count + 1)
	local token = {}
	entry.token = token
	byAttacker[attacker] = entry
	showMarks(model)
	task.delay(duration, function()
		if byAttacker[attacker] == entry and entry.token == token then
			byAttacker[attacker] = nil
			showMarks(model)
		end
	end)
end

-- Removes this attacker's marks from the unit and returns how many there were.
function StatusService.takeLightMarks(model: Model, attacker: Player): number
	local byAttacker = lightMarks[model]
	local entry = byAttacker and byAttacker[attacker]
	if not entry then
		return 0
	end
	byAttacker[attacker] = nil
	showMarks(model)
	return entry.count
end

function StatusService.lightMarksOf(model: Model, attacker: Player): number
	local byAttacker = lightMarks[model]
	local entry = byAttacker and byAttacker[attacker]
	return if entry then entry.count else 0
end

-- More damage dealt and healing done (Siraj's ignition): value 0.1 = +10%.
function StatusService.power(model: Model, value: number, duration: number)
	model:SetAttribute("PowerValue", value)
	model:SetAttribute("PowerUntil", now() + duration)
end

function StatusService.addHealOverTime(healer: Player?, target: Model, perSecond: number, duration: number)
	table.insert(hots, {
		healer = healer,
		target = target,
		perSecond = perSecond,
		endTime = now() + duration,
	})
end

function StatusService.start()
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.25 then
			return
		end
		local step = accumulator
		accumulator = 0
		local t = now()
		for i = #hots, 1, -1 do
			local entry = hots[i]
			if t >= entry.endTime or not CombatService.isAlive(entry.target) then
				table.remove(hots, i)
			else
				CombatService.heal(entry.healer, entry.target, entry.perSecond * step)
			end
		end
	end)
end

return StatusService
