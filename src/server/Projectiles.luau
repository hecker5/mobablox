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
	Wave = { size = Vector3.new(10, 6, 1), shape = Enum.PartType.Block },
}

local function makeVisual(visualName: string?, color: Color3, cframe: CFrame)
	local spec = VISUALS[visualName or "Bolt"] or VISUALS.Bolt
	local part = Instance.new("Part")
	part.Name = "Projectile"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Shape = spec.shape
	part.Size = spec.size
	part.Material = Enum.Material.Neon
	part.Color = color
	part.CFrame = cframe
	if visualName == "Wave" then
		part.Transparency = 0.35
	end
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 8
	light.Brightness = 1.5
	light.Parent = part
	part.Parent = CombatService.effectsFolder
	return part, spec.spin
end

-- opts = {
--   owner: Player, team: string, origin: Vector3, direction: Vector3 (unit),
--   speed, range, hitRadius, visual, color, pierce, ignore = { Instance },
--   barrierDamage: number?,
--   onHitUnit: (model, position) -> (),
--   onImpact: (position, directModel?) -> ()   -- called once when the projectile ends on impact
-- }
function Projectiles.fire(opts)
	local cframe = CFrame.lookAt(opts.origin, opts.origin + opts.direction)
	local part, spin = makeVisual(opts.visual, opts.color, cframe)
	local projectile = {
		opts = opts,
		position = opts.origin,
		direction = opts.direction,
		travelled = 0,
		part = part,
		spin = spin,
		angle = 0,
		hitModels = {},
		ignore = CombatService.ignoreList(opts.team, opts.ignore, false),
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
	local distance = math.min(opts.speed * dt, opts.range - projectile.travelled)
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
			Barriers.damage(hit.part, opts.barrierDamage or opts.damage or 0)
			finish(projectile, index, hit.position)
			return true
		elseif hit.kind == "unit" and not projectile.hitModels[hit.model] then
			projectile.hitModels[hit.model] = true
			if CombatService.isEnemy(opts.team, hit.model) and opts.onHitUnit then
				task.spawn(opts.onHitUnit, hit.model, hit.position)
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

	projectile.position += displacement
	projectile.travelled += distance
	local cframe = CFrame.lookAt(projectile.position, projectile.position + projectile.direction)
	if projectile.spin then
		projectile.angle += dt * 25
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
