-- Server-simulated projectiles (rockets, thrown spear/scythe, star bolts, waves).
-- Each projectile is stepped with a spherecast every frame.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Barriers = require(script.Parent.Barriers)
local CombatService = require(script.Parent.CombatService)

local Projectiles = {}

local active = {}

local VISUALS = {
	Rocket = { size = Vector3.new(0.5, 0.5, 1.6), shape = Enum.PartType.Block },
	Spear = { size = Vector3.new(0.3, 0.3, 6), shape = Enum.PartType.Block },
	Scythe = { size = Vector3.new(0.3, 2.5, 2.5), shape = Enum.PartType.Block, spin = true },
	Star = { size = Vector3.new(0.8, 0.8, 0.8), shape = Enum.PartType.Ball },
	Bolt = { size = Vector3.new(1.2, 1.2, 1.2), shape = Enum.PartType.Ball },
	LightOrb = { size = Vector3.new(1.5, 1.5, 1.5), shape = Enum.PartType.Ball, glow = 12 }, -- Siraj's sparks
	LightBall = { size = Vector3.new(2.6, 2.6, 2.6), shape = Enum.PartType.Ball, glow = 18 }, -- Siraj's vortex
	Wave = { size = Vector3.new(10, 6, 1), shape = Enum.PartType.Block },
	Arrow = { size = Vector3.new(0.25, 0.25, 3), shape = Enum.PartType.Block },
	Water = { size = Vector3.new(1.3, 1.3, 1.3), shape = Enum.PartType.Ball },
	-- A thin crescent of light sent out by a sword swing (Barq)
	Slash = { size = Vector3.new(5.5, 0.4, 1.6), shape = Enum.PartType.Block, lens = true },
	-- A long, low wave (Ghaith's flood)
	FlatWave = { size = Vector3.new(9, 1, 1.4), shape = Enum.PartType.Block },
	-- A rock torn out of the ground (Sakhr)
	Boulder = { size = Vector3.new(2.6, 2.6, 2.6), shape = Enum.PartType.Ball, spin = true, solid = true },
}

local function makeVisual(visualName: string?, color: Color3, cframe: CFrame, scale: number?)
	local spec = VISUALS[visualName or "Bolt"] or VISUALS.Bolt
	local size = spec.size * (scale or 1)
	local part = Instance.new("Part")
	part.Name = "Projectile"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Shape = spec.shape
	part.Size = size
	part.Material = if spec.solid then Enum.Material.Slate else Enum.Material.Neon
	part.Color = if spec.solid then Color3.fromRGB(150, 110, 80) else color
	part.CFrame = cframe
	if visualName == "Wave" or visualName == "FlatWave" or visualName == "Slash" then
		part.Transparency = 0.35
	end
	if spec.lens then
		-- A thin glowing lens (sharp ends) instead of a box: reads as a blade of energy
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = spec.glow or 8
	light.Brightness = if spec.glow then 2.5 else 1.5
	light.Parent = part

	-- Glowing trail behind the projectile
	local width = math.max(0.3, math.min(size.X, size.Y) * 0.5)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, width, 0)
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -width, 0)
	a1.Parent = part
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(color)
	trail.LightEmission = 1
	trail.Lifetime = if visualName == "Wave" or visualName == "FlatWave" then 0.35 else 0.2
	trail.Transparency = NumberSequence.new(0.3, 1)
	trail.Parent = part

	-- Particles: smoke for rockets, sparkles for magic
	local emitter = Instance.new("ParticleEmitter")
	if visualName == "Rocket" or visualName == "Boulder" then
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Color = ColorSequence.new(Color3.fromRGB(120, 110, 100))
		emitter.Size = NumberSequence.new(0.6, 2.5)
		emitter.Transparency = NumberSequence.new(0.4, 1)
		emitter.Lifetime = NumberRange.new(0.5, 0.9)
		emitter.Rate = 60
		emitter.Speed = NumberRange.new(1, 2)
	else
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(color)
		emitter.LightEmission = 1
		emitter.Size = NumberSequence.new(0.4, 0)
		emitter.Lifetime = NumberRange.new(0.2, 0.4)
		emitter.Rate = if visualName == "Wave" then 80 elseif spec.glow then 60 else 30
		emitter.Speed = NumberRange.new(1, 3)
		emitter.SpreadAngle = Vector2.new(180, 180)
	end
	emitter.Parent = part

	part.Parent = CombatService.effectsFolder
	return part, spec.spin
end

-- opts = {
--   owner: Player, team: string, origin: Vector3, direction: Vector3 (unit),
--   speed, range, hitRadius, visual, color, pierce, ignore = { Instance },
--   gravity: number? (studs/s^2: the shot falls in an arc, e.g. Ghaith's splash),
--   barrierDamage: number?,
--   onHitUnit: (model, position) -> (),
--   onImpact: (position, directModel?) -> ()   -- called once when the projectile ends on impact
--   scale: number? (bigger or smaller visual), roll: number? (radians: tilts the visual
--   around its flight line, e.g. a slanted sword wave), spinSpeed: number?
-- }
function Projectiles.fire(opts)
	local cframe = CFrame.lookAt(opts.origin, opts.origin + opts.direction)
	local part, spin = makeVisual(opts.visual, opts.color, cframe * CFrame.Angles(0, 0, opts.roll or 0), opts.scale)
	if opts.chainOwner then
		-- The client draws a chain from the thrower to this projectile (Hassad's hook)
		part:SetAttribute("ChainOwner", opts.chainOwner.Name)
		part:SetAttribute("ChainColor", opts.color)
	end
	local projectile = {
		opts = opts,
		position = opts.origin,
		direction = opts.direction,
		velocity = opts.direction * opts.speed,
		travelled = 0,
		part = part,
		spin = spin,
		angle = 0,
		hitModels = {},
		ignore = CombatService.ignoreList(opts.team, opts.ignore, opts.hitAllies == true),
	}
	table.insert(active, projectile)
	return projectile
end

local function finish(projectile, index, impactPos: Vector3?, directModel: Model?)
	table.remove(active, index)
	projectile.part:Destroy()
	if impactPos and projectile.opts.onImpact then
		task.spawn(projectile.opts.onImpact, impactPos, directModel)
	end
end

local function step(projectile, index, dt): boolean
	local opts = projectile.opts
	if opts.gravity then
		projectile.velocity -= Vector3.new(0, opts.gravity * dt, 0)
		projectile.direction = projectile.velocity.Unit
	end
	local distance = math.min(projectile.velocity.Magnitude * dt, opts.range - projectile.travelled)
	if distance <= 0 then
		finish(projectile, index, if opts.explodeAtEnd then projectile.position else nil)
		return true
	end

	local params = CombatService.rayParams(projectile.ignore)
	local radius = opts.hitRadius or 0.5
	local displacement = projectile.direction * distance

	-- Keep casting from the hit point while piercing through units
	while true do
		local result = Workspace:Spherecast(projectile.position, radius, displacement, params)
		local hit = CombatService.classify(result)
		if not hit then
			break
		end
		if hit.kind == "barrier" then
			Barriers.damage(hit.part, opts.barrierDamage or opts.damage or 0, hit.position)
			finish(projectile, index, hit.position)
			return true
		elseif hit.kind == "unit" and not projectile.hitModels[hit.model] then
			projectile.hitModels[hit.model] = true
			if CombatService.isEnemy(opts.team, hit.model) and opts.onHitUnit then
				task.spawn(opts.onHitUnit, hit.model, hit.position)
			elseif opts.onHitAlly and CombatService.isAlly(opts.team, hit.model) then
				task.spawn(opts.onHitAlly, hit.model, hit.position)
			end
			if not opts.pierce then
				finish(projectile, index, hit.position, hit.model)
				return true
			end
			-- Ignore this unit for the rest of the flight
			table.insert(projectile.ignore, hit.model)
			params = CombatService.rayParams(projectile.ignore)
		elseif hit.kind == "world" then
			finish(projectile, index, hit.position)
			return true
		else
			break
		end
	end

	-- Wide waves: units within sweepRadius of the path are hit too, while
	-- the narrow spherecast above decides what stops the projectile
	if opts.sweepRadius then
		local center = projectile.position + displacement * 0.5
		for _, unit in CombatService.unitsInRadius(center, opts.sweepRadius + distance * 0.5) do
			if not projectile.hitModels[unit] and not table.find(opts.ignore or {}, unit) then
				local unitRoot = CombatService.getRoot(unit)
				local rel = unitRoot.Position - projectile.position
				local along = math.clamp(rel:Dot(projectile.direction), 0, distance)
				local closest = projectile.position + projectile.direction * along
				if (unitRoot.Position - closest).Magnitude <= opts.sweepRadius then
					projectile.hitModels[unit] = true
					if CombatService.isEnemy(opts.team, unit) and opts.onHitUnit then
						task.spawn(opts.onHitUnit, unit, unitRoot.Position)
					elseif opts.onHitAlly and CombatService.isAlly(opts.team, unit) then
						task.spawn(opts.onHitAlly, unit, unitRoot.Position)
					end
				end
			end
		end
	end

	projectile.position += displacement
	projectile.travelled += distance
	local cframe = CFrame.lookAt(projectile.position, projectile.position + projectile.direction)
	if opts.roll then
		cframe *= CFrame.Angles(0, 0, opts.roll)
	end
	if projectile.spin then
		projectile.angle += dt * (opts.spinSpeed or 25)
		cframe *= CFrame.Angles(projectile.angle, 0, 0)
	end
	projectile.part.CFrame = cframe
	return false
end

function Projectiles.start()
	RunService.Heartbeat:Connect(function(dt)
		for index = #active, 1, -1 do
			local projectile = active[index]
			local ok, err = pcall(step, projectile, index, dt)
			if not ok then
				warn("[KAFU] projectile error:", err)
				if active[index] == projectile then
					table.remove(active, index)
					projectile.part:Destroy()
				end
			end
		end
	end)
end

return Projectiles
