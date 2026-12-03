-- Damage, healing, targeting and kills. Everything goes through here so the
-- server stays the single source of truth.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Combat)
local Config = require(Shared.Config)
local Heroes = require(Shared.Heroes)
local Remotes = require(Shared.Remotes)

local Barriers = require(script.Parent.Barriers)
local PlayerState = require(script.Parent.PlayerState)

local CombatService = {}

local HitMarker = Remotes.get("HitMarker")
local KillFeed = Remotes.get("KillFeed")
local KillConfirm = Remotes.get("KillConfirm")
local EffectRemote = Remotes.get("Effect")

local effectsFolder = Instance.new("Folder")
effectsFolder.Name = "KafuEffects"
effectsFolder.Parent = Workspace
CombatService.effectsFolder = effectsFolder

local dummiesFolder = Instance.new("Folder")
dummiesFolder.Name = "KafuDummies"
dummiesFolder.Parent = Workspace
CombatService.dummiesFolder = dummiesFolder

local killCallbacks = {}
local parryCallbacks = {}
local lastDamager = setmetatable({}, { __mode = "k" })

function CombatService.now(): number
	return Workspace:GetServerTimeNow()
end

function CombatService.effect(name: string, data)
	EffectRemote:FireAllClients(name, data)
end

function CombatService.onKill(callback)
	table.insert(killCallbacks, callback)
end

-- Called when a unit with an active perfect-parry window is hit: callback(target, attacker)
function CombatService.onParry(callback)
	table.insert(parryCallbacks, callback)
end

---------------------------------------------------------------------------
-- Units (player characters + training dummies)
---------------------------------------------------------------------------

function CombatService.teamOfPlayer(player: Player?): string?
	if player and player.Team then
		return player.Team.Name
	end
	return nil
end

function CombatService.getTeam(model: Model?): string?
	if not model then
		return nil
	end
	local player = Players:GetPlayerFromCharacter(model)
	if player then
		return CombatService.teamOfPlayer(player)
	end
	return model:GetAttribute("KafuTeam")
end

function CombatService.getHumanoid(model: Instance?): Humanoid?
	if not model then
		return nil
	end
	return model:FindFirstChildOfClass("Humanoid")
end

function CombatService.getRoot(model: Instance?): BasePart?
	if not model then
		return nil
	end
	return model:FindFirstChild("HumanoidRootPart")
end

function CombatService.isAlive(model: Model?): boolean
	if not model or not model.Parent then
		return false
	end
	local humanoid = CombatService.getHumanoid(model)
	return humanoid ~= nil and humanoid.Health > 0 and CombatService.getRoot(model) ~= nil
end

function CombatService.isEnemy(team: string?, model: Model?): boolean
	local other = CombatService.getTeam(model)
	return team ~= nil and other ~= nil and other ~= team
end

function CombatService.isAlly(team: string?, model: Model?): boolean
	local other = CombatService.getTeam(model)
	return team ~= nil and other == team
end

function CombatService.units()
	local list = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and CombatService.isAlive(character) then
			table.insert(list, character)
		end
	end
	for _, dummy in dummiesFolder:GetChildren() do
		if dummy:IsA("Model") and CombatService.isAlive(dummy) then
			table.insert(list, dummy)
		end
	end
	return list
end

function CombatService.modelFromPart(part: Instance?): Model?
	local current = part
	while current and current ~= Workspace do
		if current:IsA("Model") and current:FindFirstChildOfClass("Humanoid") then
			return current
		end
		current = current.Parent
	end
	return nil
end

---------------------------------------------------------------------------
-- Raycasts
---------------------------------------------------------------------------

-- Builds the ignore list for an attacker: effects, own team's barriers, allied characters.
function CombatService.ignoreList(team: string?, extra, hitAllies: boolean?)
	local list = { effectsFolder }
	local ownBarriers = Barriers.folderFor(team)
	if ownBarriers then
		table.insert(list, ownBarriers)
	end
	if extra then
		for _, item in extra do
			table.insert(list, item)
		end
	end
	if not hitAllies and team then
		for _, unit in CombatService.units() do
			if CombatService.isAlly(team, unit) then
				table.insert(list, unit)
			end
		end
	end
	return list
end

function CombatService.rayParams(ignore)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	return params
end

-- Classifies a raycast result into { kind = "unit" | "barrier" | "world", ... }
function CombatService.classify(result: RaycastResult?)
	if not result then
		return nil
	end
	local hit = {
		position = result.Position,
		normal = result.Normal,
		part = result.Instance,
	}
	if Barriers.isBarrier(result.Instance) then
		hit.kind = "barrier"
	else
		local model = CombatService.modelFromPart(result.Instance)
		if model then
			hit.kind = "unit"
			hit.model = model
			hit.isHead = result.Instance.Name == "Head"
		else
			hit.kind = "world"
		end
	end
	return hit
end

function CombatService.raycast(origin: Vector3, direction: Vector3, team: string?, extraIgnore, hitAllies: boolean?)
	local params = CombatService.rayParams(CombatService.ignoreList(team, extraIgnore, hitAllies))
	return CombatService.classify(Workspace:Raycast(origin, direction, params))
end

-- True if nothing (world or enemy barrier) blocks the line between a point and a unit.
function CombatService.hasLineOfSight(fromPos: Vector3, model: Model, team: string?, extraIgnore): boolean
	local root = CombatService.getRoot(model)
	if not root then
		return false
	end
	local offset = root.Position - fromPos
	if offset.Magnitude < 0.5 then
		return true
	end
	-- Allies are ignored, so they never block (and an allied target simply returns no hit).
	local hit = CombatService.raycast(fromPos, offset, team, extraIgnore, false)
	return hit == nil or hit.model == model
end

---------------------------------------------------------------------------
-- Spatial queries
---------------------------------------------------------------------------

function CombatService.unitsInRadius(center: Vector3, radius: number, predicate)
	local list = {}
	for _, unit in CombatService.units() do
		local root = CombatService.getRoot(unit)
		if root and (root.Position - center).Magnitude <= radius and (not predicate or predicate(unit)) then
			table.insert(list, unit)
		end
	end
	return list
end

function CombatService.enemiesInRadius(team: string?, center: Vector3, radius: number)
	return CombatService.unitsInRadius(center, radius, function(unit)
		return CombatService.isEnemy(team, unit)
	end)
end

function CombatService.alliesInRadius(team: string?, center: Vector3, radius: number)
	return CombatService.unitsInRadius(center, radius, function(unit)
		return CombatService.isAlly(team, unit)
	end)
end

function CombatService.alliesOf(team: string?)
	local list = {}
	for _, unit in CombatService.units() do
		if CombatService.isAlly(team, unit) then
			table.insert(list, unit)
		end
	end
	return list
end

function CombatService.enemiesOf(team: string?)
	local list = {}
	for _, unit in CombatService.units() do
		if CombatService.isEnemy(team, unit) then
			table.insert(list, unit)
		end
	end
	return list
end

-- Enemies inside a cone in front of origin, with line of sight.
function CombatService.enemiesInCone(team: string?, origin: Vector3, direction: Vector3, range: number, arcDegrees: number, ignore)
	local list = {}
	local cosHalf = math.cos(math.rad(arcDegrees / 2))
	for _, unit in CombatService.units() do
		if CombatService.isEnemy(team, unit) then
			local root = CombatService.getRoot(unit)
			local offset = root.Position - origin
			local distance = offset.Magnitude
			-- +2 studs so big hitboxes right in front still count
			if distance <= range + 2 then
				local inCone = distance < 3 or offset.Unit:Dot(direction) >= cosHalf
				if inCone and CombatService.hasLineOfSight(origin, unit, team, ignore) then
					table.insert(list, unit)
				end
			end
		end
	end
	return list
end

-- Finds the unit closest to the crosshair. wantAlly picks allies (excluding self), otherwise enemies.
function CombatService.findInCrosshair(team: string?, origin: Vector3, direction: Vector3, range: number, wantAlly: boolean, maxAngle: number?, exclude: Model?)
	local best, bestAngle = nil, math.rad(maxAngle or 10)
	for _, unit in CombatService.units() do
		if unit ~= exclude then
			local valid = if wantAlly then CombatService.isAlly(team, unit) else CombatService.isEnemy(team, unit)
			if valid then
				local root = CombatService.getRoot(unit)
				local offset = root.Position - origin
				if offset.Magnitude <= range and offset.Magnitude > 0 then
					local angle = math.acos(math.clamp(offset.Unit:Dot(direction), -1, 1))
					if angle < bestAngle and CombatService.hasLineOfSight(origin, unit, team, { exclude }) then
						best, bestAngle = unit, angle
					end
				end
			end
		end
	end
	return best
end

---------------------------------------------------------------------------
-- Ult charge
---------------------------------------------------------------------------

function CombatService.addUlt(player: Player?, points: number)
	local state = PlayerState.get(player)
	if not state or not state.hero then
		return
	end
	if state.ult >= 100 then
		return
	end
	state.ult = Combat.addUlt(state.ult, points, state.hero.ultCost)
	player:SetAttribute("Ult", math.floor(state.ult))
end

---------------------------------------------------------------------------
-- Damage / heal
---------------------------------------------------------------------------

local function heroLabel(model: Model?)
	if not model then
		return ""
	end
	local hero = Heroes.get(model:GetAttribute("Hero"))
	return if hero then hero.arabic else ""
end

-- Which slot an ability name (as passed in damage info) belongs to, for the kill feed icon.
local function abilitySlot(model: Model?, abilityName: string?): string
	local hero = model and Heroes.get(model:GetAttribute("Hero"))
	if not hero or not abilityName or abilityName == "" then
		return ""
	end
	for _, slot in Heroes.Slots do
		local def = Heroes.getAbility(hero, slot)
		if def and (def.arabic == abilityName or def.name == abilityName) then
			return slot
		end
	end
	for mode, abilities in hero.modeAbilities or {} do
		for slot, def in abilities do
			if def.arabic == abilityName or def.name == abilityName then
				-- Form abilities have their own icons (Sarim's "ShieldPrimary" and so on)
				return mode .. slot
			end
		end
	end
	return ""
end

local function handleKill(attacker: Player?, victim: Model, info)
	local victimPlayer = Players:GetPlayerFromCharacter(victim)
	local attackerState = PlayerState.get(attacker)
	if attackerState and attacker.Character ~= victim then
		attackerState.stats.kills += 1
		-- Multi-kills and streaks for the kill notice
		local t = CombatService.now()
		if t - (attackerState.lastKill or 0) <= Config.MultiKillWindow then
			attackerState.multiKill = (attackerState.multiKill or 1) + 1
		else
			attackerState.multiKill = 1
		end
		attackerState.lastKill = t
		attackerState.streak = (attackerState.streak or 0) + 1
		KillConfirm:FireClient(attacker, {
			multi = attackerState.multiKill,
			streak = attackerState.streak,
			victim = if victimPlayer then victimPlayer.DisplayName else victim.Name,
		})
	end

	-- Death burst in the killer's color
	local victimRoot = CombatService.getRoot(victim)
	if victimRoot then
		local killerHero = attackerState and attackerState.hero
		CombatService.effect("Death", {
			position = victimRoot.Position,
			color = if killerHero then killerHero.color else Color3.new(1, 1, 1),
		})
	end

	local killerName = "الديرة"
	local killerTeam = nil
	if attacker then
		killerName = attacker.DisplayName
		killerTeam = CombatService.teamOfPlayer(attacker)
	end
	KillFeed:FireAllClients({
		killer = killerName,
		killerHero = attacker and heroLabel(attacker.Character) or "",
		killerTeam = killerTeam,
		victim = if victimPlayer then victimPlayer.DisplayName else victim.Name,
		victimHero = heroLabel(victim),
		victimTeam = CombatService.getTeam(victim),
		ability = info and info.ability or "",
		-- For portraits and icons in the kill notice
		killerHeroId = attacker and attacker.Character and attacker.Character:GetAttribute("Hero") or "",
		victimHeroId = victim:GetAttribute("Hero") or "",
		abilitySlot = abilitySlot(attacker and attacker.Character, info and info.ability),
		multi = if attackerState and attacker.Character ~= victim then attackerState.multiKill or 1 else 1,
	})

	for _, callback in killCallbacks do
		task.spawn(callback, attacker, victim)
	end
end

-- Deals damage. attacker may be nil (environment). info = { ability, isHead, team }
-- Returns the amount actually dealt.
-- Siraj's ignition: a short boost to everything a hero deals and heals.
function CombatService.powerOf(player: Player?): number
	local character = player and player.Character
	if character and (character:GetAttribute("PowerUntil") or 0) > CombatService.now() then
		return 1 + (character:GetAttribute("PowerValue") or 0)
	end
	return 1
end

function CombatService.damage(attacker: Player?, target: Model, amount: number, info): number
	info = info or {}
	if amount <= 0 or not CombatService.isAlive(target) then
		return 0
	end
	local attackerTeam = if attacker then CombatService.teamOfPlayer(attacker) else info.team
	if attackerTeam and not CombatService.isEnemy(attackerTeam, target) then
		return 0
	end

	local humanoid = CombatService.getHumanoid(target)
	local now = CombatService.now()
	amount *= CombatService.powerOf(attacker)
	local function active(attribute)
		return (target:GetAttribute(attribute) or 0) > now
	end

	local mods = {
		invulnerable = active("InvulnerableUntil"),
		damageReduction = if active("DRUntil") then (target:GetAttribute("DRValue") or 0) else 0,
		damageTakenMult = if active("MarkedUntil") then 1 + (target:GetAttribute("MarkedValue") or 0) else 1,
	}
	local overshield = if active("OvershieldUntil") then (target:GetAttribute("Overshield") or 0) else 0

	-- Perfect parry: the first hit inside the window triggers it (the damage is still reduced)
	if active("ParryUntil") then
		target:SetAttribute("ParryUntil", 0)
		for _, callback in parryCallbacks do
			task.spawn(callback, target, attacker)
		end
	end

	local newHealth, newOvershield, lost, absorbed = Combat.computeDamage(humanoid.Health, overshield, amount, mods)
	-- Reem's guardian arrow: health cannot drop below 1
	if newHealth < 1 and active("ImmortalUntil") then
		lost = math.max(0, humanoid.Health - 1)
		newHealth = math.min(humanoid.Health, 1)
	end
	local dealt = lost + absorbed
	if dealt <= 0 then
		return 0
	end
	target:SetAttribute("Overshield", newOvershield)
	lastDamager[target] = attacker

	if attacker then
		local state = PlayerState.get(attacker)
		if state then
			state.stats.damage += dealt
		end
		CombatService.addUlt(attacker, dealt * Config.UltPerHealth)
		local root = CombatService.getRoot(target)
		HitMarker:FireClient(attacker, {
			amount = math.floor(dealt + 0.5),
			target = target,
			position = if root then root.Position + Vector3.new(0, 2.5, 0) else nil,
			kind = if info.crit then "crit" elseif info.isHead then "head" elseif info.poison then "poison" else "damage",
			killed = newHealth <= 0,
		})
	end

	if newHealth <= 0 then
		humanoid.Health = 0
		handleKill(attacker, target, info)
	else
		humanoid.Health = newHealth
	end
	-- Heroes that live on stolen health (Hassad): a share of everything they deal
	local attackerState = attacker and PlayerState.get(attacker)
	local lifesteal = attackerState and attackerState.hero and attackerState.hero.lifesteal
	if lifesteal and attacker.Character and attacker.Character ~= target then
		CombatService.heal(attacker, attacker.Character, dealt * lifesteal, { noCredit = true })
	end
	return dealt
end

-- Heals an ally (or self). info = { noCredit = true } for lifesteal / self heals.
function CombatService.heal(healer: Player?, target: Model, amount: number, info): number
	info = info or {}
	if amount <= 0 or not CombatService.isAlive(target) then
		return 0
	end
	if healer then
		local team = CombatService.teamOfPlayer(healer)
		if healer.Character ~= target and not CombatService.isAlly(team, target) then
			return 0
		end
	end
	local humanoid = CombatService.getHumanoid(target)
	amount *= CombatService.powerOf(healer)
	local newHealth, healed = Combat.computeHeal(humanoid.Health, humanoid.MaxHealth, amount)
	if healed <= 0 then
		return 0
	end
	humanoid.Health = newHealth

	if healer and not info.noCredit then
		local state = PlayerState.get(healer)
		if state then
			state.stats.heal += healed
		end
		CombatService.addUlt(healer, healed * Config.UltPerHealth)
		-- green "+" numbers over the healed unit for the healer
		if healed >= 1 then
			HitMarker:FireClient(healer, { amount = math.floor(healed + 0.5), target = target, kind = "heal" })
		end
	end
	return healed
end

-- Environment damage (spawn room protection, falling off the map) gives the kill
-- to whoever damaged the target last, if anyone.
function CombatService.environmentDamage(target: Model, amount: number)
	if not CombatService.isAlive(target) then
		return
	end
	local humanoid = CombatService.getHumanoid(target)
	local newHealth = math.max(0, humanoid.Health - amount)
	if newHealth <= 0 then
		humanoid.Health = 0
		handleKill(lastDamager[target], target, { ability = "" })
	else
		humanoid.Health = newHealth
	end
end

return CombatService
