-- Client-side visual effects for abilities, plus enemy reveal outlines and
-- healing "+" popups. The server sends effect names + data through the
-- "Effect" remote; everything here is purely visual (and audio).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Sounds = require(Shared.Sounds)

local CameraShake = require(script.Parent.CameraShake)
local Particles = require(script.Parent.Particles)
local WeaponAnimator = require(script.Parent.WeaponAnimator)

local Effects = {}

local player = Players.LocalPlayer

local folder = Instance.new("Folder")
folder.Name = "KafuClientEffects"
folder.Parent = Workspace

local CYLINDER_UP = CFrame.Angles(0, 0, math.rad(90))
local WHITE = Color3.new(1, 1, 1)

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	for key, value in props do
		p[key] = value
	end
	p.Parent = folder
	return p
end

local function fade(instance: BasePart, duration: number, goal)
	goal = goal or {}
	goal.Transparency = 1
	TweenService:Create(instance, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
	Debris:AddItem(instance, duration + 0.05)
end

local function rootOf(model: Instance?): BasePart?
	return model and model:FindFirstChild("HumanoidRootPart")
end

local function headOf(model: Instance?): BasePart?
	return model and (model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart"))
end

local function flash(position: Vector3, color: Color3, range: number, duration: number)
	local holder = part({ Size = Vector3.one * 0.2, CFrame = CFrame.new(position), Transparency = 1 })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = 4
	light.Parent = holder
	TweenService:Create(light, TweenInfo.new(duration), { Brightness = 0 }):Play()
	Debris:AddItem(holder, duration + 0.05)
end

local function ring(position: Vector3, color: Color3, radius: number, duration: number, thickness: number?)
	local disc = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(thickness or 0.4, 2, 2),
		CFrame = CFrame.new(position + Vector3.new(0, 0.3, 0)) * CYLINDER_UP,
		Color = color,
		Transparency = 0.15,
	})
	fade(disc, duration, { Size = Vector3.new(thickness or 0.4, radius * 2, radius * 2) })
end

-- Follows a model for a while; callback(root, elapsed) runs every frame.
local function follow(model: Instance?, duration: number, callback, onEnd)
	local started = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - started
		local root = rootOf(model)
		if elapsed > duration or not root or not root.Parent then
			connection:Disconnect()
			if onEnd then
				onEnd()
			end
			return
		end
		callback(root, elapsed)
	end)
end

local function highlight(model: Instance, color: Color3, duration: number, fill: number)
	if not model or not model.Parent then
		return
	end
	local h = Instance.new("Highlight")
	h.FillColor = color
	h.OutlineColor = color
	h.FillTransparency = fill
	h.OutlineTransparency = 0.2
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = model
	Debris:AddItem(h, duration)
end

local function myTeam(): string?
	return player.Team and player.Team.Name
end

---------------------------------------------------------------------------
-- Melee
---------------------------------------------------------------------------

local function slashArc(data)
	local count = 9
	local arc = math.rad(math.min(data.arc or 90, 170))
	local base = CFrame.lookAt(data.origin, data.origin + data.direction)
	local radius = (data.range or 8) * 0.75
	for i = 0, count - 1 do
		local angle = -arc / 2 + arc * i / (count - 1)
		local cf = base * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -radius)
		local slice = part({
			Size = Vector3.new(radius * arc / count + 0.4, 0.12, 0.7),
			CFrame = cf * CFrame.Angles(0, 0, math.rad(12)),
			Color = data.color,
			Transparency = 0.25,
		})
		fade(slice, 0.2, { Size = slice.Size * Vector3.new(1.2, 1, 0.3) })
	end
end

local function thrustLine(data)
	local length = data.range or 10
	local base = CFrame.lookAt(data.origin, data.origin + data.direction)
	local line = part({
		Size = Vector3.new(0.35, 0.35, length),
		CFrame = base * CFrame.new(0, -0.3, -length / 2),
		Color = data.color,
		Transparency = 0.2,
	})
	fade(line, 0.18, { Size = Vector3.new(0.05, 0.05, length * 1.2) })
	local tip = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 1.2,
		CFrame = base * CFrame.new(0, -0.3, -length),
		Color = data.color,
	})
	fade(tip, 0.2, { Size = Vector3.one * 3 })
end

local function flame(data)
	local base = CFrame.lookAt(data.origin, data.origin + data.direction)
	for i = 1, 4 do
		local distance = (data.range or 10) * i / 4
		local ball = part({
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * (0.8 + i * 0.5),
			CFrame = base * CFrame.new((math.random() - 0.5) * i * 0.4, (math.random() - 0.5) * i * 0.4, -distance),
			Color = Color3.fromRGB(255, 140 - i * 15, 40),
			Transparency = 0.3,
		})
		fade(ball, 0.2, { Size = ball.Size * 1.5 })
	end
	if math.random() < 0.5 then
		Particles.burst((base * CFrame.new(0, 0, -(data.range or 10) * 0.6)).Position, "Fire", nil, 0.4)
	end
end

local SWING_SOUNDS = {
	Overhead = "Heavy",
	Thrust = "Thrust",
	Stab = "Thrust",
	Bash = "Heavy",
}

local handlers = {}

handlers.Swing = function(data)
	WeaponAnimator.play(data.model, data.style, data.color)
	if data.visual == "Flame" then
		flame(data)
	else
		local delay = if data.style == "Overhead" then 0.2 else 0.06
		task.delay(delay, function()
			if data.style == "Thrust" or data.style == "Stab" then
				thrustLine(data)
			elseif data.origin then
				slashArc(data)
			end
		end)
		Sounds.play(SWING_SOUNDS[data.style] or "Slash", data.origin)
	end
	for _, position in data.hits or {} do
		Particles.burst(position, "Sparks", data.color)
		flash(position, data.color, 8, 0.15)
	end
	if data.hits and #data.hits > 0 then
		CameraShake.shake(if data.style == "Overhead" then 0.6 else 0.25, data.origin, 30)
	end
end

-- Old name kept for compatibility
handlers.Slash = function(data)
	slashArc(data)
end

---------------------------------------------------------------------------
-- Guns and projectiles
---------------------------------------------------------------------------

handlers.Tracer = function(data)
	local from, to = data.from, data.to
	local length = (to - from).Magnitude
	if length < 0.1 then
		return
	end
	local width = data.width or 0.1
	local beam = part({
		Size = Vector3.new(width, width, length),
		CFrame = CFrame.lookAt((from + to) / 2, to),
		Color = data.color,
		Transparency = 0.1,
	})
	fade(beam, if width > 0.2 then 0.25 else 0.08)
	-- Muzzle flash
	local muzzle = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * (width * 6 + 0.6),
		CFrame = CFrame.new(from),
		Color = Color3.fromRGB(255, 230, 150),
	})
	fade(muzzle, 0.06)
	flash(from, Color3.fromRGB(255, 210, 140), 10, 0.08)
	if data.hit then
		Particles.burst(to, "Sparks", data.color, if width > 0.2 then 1.2 else 0.4)
	end
	Sounds.play(data.sound or "Shot", from)
end

handlers.Launch = function(data)
	flash(data.position, data.color, 12, 0.15)
	Particles.burst(data.position, "Sparks", data.color, 0.5)
	Sounds.play(data.sound or "Throw", data.position)
end

handlers.Explosion = function(data)
	local radius = data.radius or 5
	local ball = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one,
		CFrame = CFrame.new(data.position),
		Color = Color3.fromRGB(255, 170, 70),
		Transparency = 0.1,
	})
	fade(ball, 0.35, { Size = Vector3.one * radius * 2, Color = data.color or WHITE })
	ring(data.position - Vector3.new(0, 0.5, 0), data.color or WHITE, radius * 1.3, 0.4)
	Particles.burst(data.position, "Fire", nil, 0.8)
	Particles.burst(data.position, "Smoke", nil, 0.8)
	Particles.burst(data.position, "Sparks", data.color, 0.8)
	flash(data.position, Color3.fromRGB(255, 170, 90), radius * 4, 0.35)
	Sounds.play("Explosion", data.position)
	CameraShake.shake(0.7, data.position, 50)
end

handlers.Shockwave = function(data)
	local radius = data.radius or 10
	ring(data.position, data.color, radius, 0.45)
	ring(data.position, WHITE, radius * 0.6, 0.3, 0.2)
	Particles.burst(data.position + Vector3.new(0, 0.5, 0), "Dust", nil, 1)
	Sounds.play("Heavy", data.position, 0.7)
	CameraShake.shake(0.8, data.position, 45)
end

handlers.Sparks = function(data)
	Particles.burst(data.position, "Sparks", data.color)
	flash(data.position, data.color, 8, 0.12)
end

handlers.Lightning = function(data)
	local from, to = data.from, data.to
	local segments = 6
	local previous = from
	for i = 1, segments do
		local point = from:Lerp(to, i / segments)
		if i < segments then
			point += Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2.5
		end
		local length = (point - previous).Magnitude
		if length > 0.05 then
			local bolt = part({
				Size = Vector3.new(0.25, 0.25, length),
				CFrame = CFrame.lookAt((previous + point) / 2, point),
				Color = data.color,
			})
			fade(bolt, 0.3)
		end
		previous = point
	end
	flash(to, data.color, 14, 0.2)
end

handlers.BarrierHit = function(data)
	local ripple = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 0.6,
		CFrame = CFrame.new(data.position),
		Color = data.color or WHITE,
		Material = Enum.Material.ForceField,
		Transparency = 0,
	})
	fade(ripple, 0.25, { Size = Vector3.one * 4 })
	Particles.burst(data.position, "Sparks", data.color, 0.3)
end

---------------------------------------------------------------------------
-- Areas (ultimates etc.)
---------------------------------------------------------------------------

local function groundDisc(data)
	local radius = data.radius or 10
	return part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, radius * 2, radius * 2),
		CFrame = CFrame.new(data.position) * CYLINDER_UP,
		Color = data.color,
		Transparency = 0.75,
	})
end

local function quake(data)
	local radius = data.radius or 16
	local center = data.position - Vector3.new(0, 2.8, 0)
	handlers.Shockwave({ position = center, radius = radius, color = data.color })
	ring(center, Color3.fromRGB(150, 104, 72), radius * 1.1, 0.8, 0.8)
	-- Rocks thrown out of the ground
	for i = 1, 12 do
		local angle = i / 12 * math.pi * 2
		local distance = radius * (0.35 + math.random() * 0.6)
		local start = center + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
		local rock = part({
			Size = Vector3.new(1.5, 1.2, 1.4) * (0.7 + math.random() * 0.8),
			CFrame = CFrame.new(start) * CFrame.Angles(math.random() * 3, math.random() * 3, 0),
			Color = Color3.fromRGB(150, 104, 72),
			Material = Enum.Material.Slate,
		})
		local peak = start + Vector3.new(0, 4 + math.random() * 4, 0)
		TweenService:Create(rock, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(peak) * CFrame.Angles(math.random() * 6, math.random() * 6, 0),
		}):Play()
		task.delay(0.35, function()
			TweenService:Create(rock, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = CFrame.new(start - Vector3.new(0, 1, 0)),
				Transparency = 1,
			}):Play()
		end)
		Debris:AddItem(rock, 0.8)
	end
	Particles.burst(center + Vector3.new(0, 1, 0), "Dust", nil, 2)
	Sounds.play("Explosion", center, 0.6)
	CameraShake.shake(1.6, center, 70)
end

local function barrage(data)
	local radius = data.radius or 14
	local duration = data.duration or 2.5
	local center = data.position
	local started = os.clock()
	task.spawn(function()
		while os.clock() - started < duration do
			local offset = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * radius * 1.8
			local target = center + offset
			local sky = target + Vector3.new(-12, 70, 8)
			local rocket = part({
				Size = Vector3.new(0.6, 0.6, 2.2),
				CFrame = CFrame.lookAt(sky, target),
				Color = data.color,
			})
			local trail = Instance.new("Fire")
			trail.Size = 3
			trail.Heat = 0
			trail.Parent = rocket
			TweenService:Create(rocket, TweenInfo.new(0.35, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(target, target + (target - sky).Unit) }):Play()
			task.delay(0.35, function()
				rocket:Destroy()
				local ball = part({
					Shape = Enum.PartType.Ball,
					Size = Vector3.one,
					CFrame = CFrame.new(target),
					Color = Color3.fromRGB(255, 170, 70),
				})
				fade(ball, 0.3, { Size = Vector3.one * 7 })
				Particles.burst(target, "Fire", nil, 0.5)
				Particles.burst(target, "Smoke", nil, 0.4)
				if math.random() < 0.5 then
					Sounds.play("Explosion", target, 1.2)
				end
				CameraShake.shake(0.4, target, 40)
			end)
			task.wait(0.11)
		end
	end)
	local disc = groundDisc(data)
	disc.Color = Color3.fromRGB(255, 80, 60)
	task.delay(duration, function()
		fade(disc, 0.3)
	end)
end

local function dawnLight(data)
	local radius = data.radius or 22
	local pillar = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(80, 6, 6),
		Color = Color3.fromRGB(255, 220, 140),
		Transparency = 0.55,
	})
	local disc = groundDisc(data)
	disc.Color = Color3.fromRGB(255, 210, 120)
	local root = rootOf(data.follow)
	if root then
		Particles.attach(root, "Embers", Color3.fromRGB(255, 190, 90), data.duration or 4, 40)
	end
	follow(data.follow, data.duration or 4, function(r, elapsed)
		local ground = r.Position - Vector3.new(0, 2.8, 0)
		pillar.CFrame = CFrame.new(ground + Vector3.new(0, 40, 0)) * CYLINDER_UP
		pillar.Size = Vector3.new(80, 5 + math.sin(elapsed * 6), 5 + math.sin(elapsed * 6))
		disc.CFrame = CFrame.new(ground + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, elapsed, 0) * CYLINDER_UP
		disc.Transparency = 0.6 + 0.15 * math.sin(elapsed * 8)
	end, function()
		fade(pillar, 0.4)
		fade(disc, 0.4)
	end)
	ring(data.position, Color3.fromRGB(255, 220, 140), radius, 0.6)
	Sounds.play("Ultimate", data.position, 1.3)
end

local function harvest(data)
	local disc = groundDisc(data)
	disc.Color = data.color
	WeaponAnimator.spin(data.follow, data.duration or 3, data.color)
	local lastSmoke = 0
	follow(data.follow, data.duration or 3, function(root, elapsed)
		local ground = root.Position - Vector3.new(0, 2.8, 0)
		disc.CFrame = CFrame.new(ground + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, elapsed * 12, 0) * CYLINDER_UP
		disc.Transparency = 0.55 + 0.2 * math.sin(elapsed * 14)
		if elapsed - lastSmoke > 0.2 then
			lastSmoke = elapsed
			Particles.burst(root.Position, "Dark", data.color, 0.6)
			Sounds.play("Slash", root.Position, 0.8)
		end
	end, function()
		fade(disc, 0.3)
	end)
end

handlers.Area = function(data)
	local style = data.style
	if style == "Shockwave" then
		quake(data)
		return
	elseif style == "Burst" then
		ring(data.position, data.color, data.radius or 10, 0.45)
		Particles.burst(data.position, "Stars", data.color, 2)
		Particles.burst(data.position, "Heal", nil, 1.5)
		flash(data.position, data.color, 20, 0.3)
		Sounds.play("Magic", data.position, 0.8)
		return
	elseif style == "Barrage" then
		barrage(data)
		return
	elseif style == "Glow" then
		dawnLight(data)
		return
	elseif style == "Spin" then
		harvest(data)
		return
	end
	-- Default: a glowing disc
	local disc = groundDisc(data)
	task.delay(data.duration or 1, function()
		fade(disc, 0.3)
	end)
end

---------------------------------------------------------------------------
-- Movement
---------------------------------------------------------------------------

local function afterimage(model: Model, color: Color3)
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" and child.Transparency < 1 then
			local ghost = part({
				Size = child.Size,
				CFrame = child.CFrame,
				Color = color,
				Material = Enum.Material.ForceField,
				Transparency = 0.2,
			})
			fade(ghost, 0.35)
		end
	end
end

handlers.Dash = function(data)
	local model = data.model
	local root = rootOf(model)
	if not root then
		return
	end
	local duration = data.duration or 0.3
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 1.2, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -1.2, 0)
	a1.Parent = root
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(data.color)
	trail.LightEmission = 1
	trail.Lifetime = 0.3
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Parent = root
	Debris:AddItem(trail, duration + 0.4)
	Debris:AddItem(a0, duration + 0.4)
	Debris:AddItem(a1, duration + 0.4)
	-- Ghost images along the path
	for i = 0, 3 do
		task.delay(duration * i / 4, function()
			if model.Parent then
				afterimage(model, data.color)
			end
		end)
	end
	Particles.burst(root.Position - Vector3.new(0, 2.5, 0), "Dust", nil, 0.4)
	Sounds.play("Whoosh", root.Position)
end

handlers.Float = function(data)
	local root = rootOf(data.model)
	if not root then
		return
	end
	local preset = if data.kind == "Glide" then "Embers" else "Stars"
	Particles.attach(root, preset, data.color, data.duration or 2, 35)
	ring(root.Position - Vector3.new(0, 2.8, 0), data.color, 5, 0.4)
	Sounds.play("Whoosh", root.Position, 0.8)
end

---------------------------------------------------------------------------
-- Heal beam
---------------------------------------------------------------------------

local beams = {}

handlers.Beam = function(data)
	local owner = data.owner
	local existing = beams[owner]
	if existing then
		existing:Destroy()
		beams[owner] = nil
	end
	if not data.on then
		return
	end
	local ownerTool = owner and owner:FindFirstChildOfClass("Tool")
	local fromPart = (ownerTool and ownerTool:FindFirstChild("Handle")) or rootOf(owner)
	local toPart = rootOf(data.target)
	if not fromPart or not toPart then
		return
	end
	local holder = Instance.new("Folder")
	holder.Name = "HealBeam"
	local a0 = Instance.new("Attachment")
	a0.Parent = fromPart
	local a1 = Instance.new("Attachment")
	a1.Parent = toPart
	local function makeBeam(width: number, transparency: number, speed: number)
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Color = ColorSequence.new(data.color)
		beam.LightEmission = 1
		beam.Width0 = width
		beam.Width1 = width * 1.5
		beam.FaceCamera = true
		beam.CurveSize0 = 1.5
		beam.CurveSize1 = -1
		beam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		beam.TextureSpeed = speed
		beam.TextureLength = 3
		beam.Transparency = NumberSequence.new(transparency)
		beam.Parent = holder
	end
	makeBeam(0.7, 0.15, 1.5)
	makeBeam(1.8, 0.7, -1)
	local glow = Particles.attach(toPart, "Heal", nil, 60, 10)
	holder.Parent = folder
	holder.Destroying:Connect(function()
		a0:Destroy()
		a1:Destroy()
		if glow then
			glow:Destroy()
		end
	end)
	beams[owner] = holder
end

---------------------------------------------------------------------------
-- Buffs and statuses
---------------------------------------------------------------------------

handlers.Buff = function(data)
	local model = data.model
	local duration = math.min(data.duration or 1, 8)
	local root = rootOf(model)
	if not root then
		return
	end
	local kind = data.kind
	if kind == "HealOverTime" then
		-- Small stars orbiting the ally (Najma's Galaxy)
		local orbs = {}
		for i = 1, 3 do
			orbs[i] = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.7, Color = data.color })
		end
		Particles.attach(root, "Heal", nil, duration, 6)
		follow(model, duration, function(r, elapsed)
			for i, orb in orbs do
				local angle = elapsed * 4 + i * math.pi * 2 / 3
				orb.CFrame = CFrame.new(r.Position + Vector3.new(math.cos(angle) * 2.6, 0.8 + math.sin(elapsed * 3 + i) * 0.8, math.sin(angle) * 2.6))
			end
		end, function()
			for _, orb in orbs do
				fade(orb, 0.3)
			end
		end)
		highlight(model, data.color, duration, 0.85)
	elseif kind == "Overshield" then
		local bubble = part({
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 7,
			Color = Color3.fromRGB(255, 210, 80),
			Material = Enum.Material.ForceField,
			Transparency = 0,
		})
		follow(model, duration, function(r)
			bubble.CFrame = r.CFrame
		end, function()
			fade(bubble, 0.3)
		end)
		highlight(model, Color3.fromRGB(255, 210, 80), duration, 0.8)
		Sounds.play("Magic", root.Position, 0.7)
	elseif kind == "DamageReduction" then
		highlight(model, Color3.fromRGB(140, 210, 255), duration, 0.6)
		Particles.burst(root.Position, "Sparks", Color3.fromRGB(140, 210, 255), 0.8)
		Sounds.play("Draw", root.Position)
	elseif kind == "FireRate" then
		highlight(model, Color3.fromRGB(255, 220, 80), duration, 0.8)
		local tool = model:FindFirstChildOfClass("Tool")
		local handle = tool and tool:FindFirstChild("Handle")
		if handle then
			Particles.attach(handle, "Embers", Color3.fromRGB(255, 200, 60), duration, 25)
		end
		Sounds.play("Magic", root.Position, 1.2)
	else
		highlight(model, data.color, duration, 0.75)
	end
end

handlers.ShieldBreak = function(data)
	local root = rootOf(data.model)
	if root then
		local position = root.Position + root.CFrame.LookVector * 3
		local burst = part({
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 2,
			CFrame = CFrame.new(position),
			Color = Color3.fromRGB(200, 230, 255),
			Material = Enum.Material.ForceField,
		})
		fade(burst, 0.4, { Size = Vector3.one * 12 })
		Particles.burst(position, "Sparks", Color3.fromRGB(200, 230, 255), 2)
		Sounds.play("Explosion", position, 1.5)
	end
end

handlers.Status = function(data)
	local model = data.model
	local head = headOf(model)
	if not head then
		return
	end
	local duration = data.duration or 1
	if data.kind == "Mark" then
		local billboard = Instance.new("BillboardGui")
		billboard.Size = UDim2.fromOffset(46, 46)
		billboard.StudsOffset = Vector3.new(0, 3, 0)
		billboard.AlwaysOnTop = true
		billboard.Adornee = head
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Size = UDim2.fromScale(1, 1)
		text.Text = "☠"
		text.TextScaled = true
		text.TextColor3 = Color3.fromRGB(200, 80, 255)
		text.TextStrokeTransparency = 0.3
		text.Parent = billboard
		billboard.Parent = folder
		Debris:AddItem(billboard, duration)
		highlight(model, Color3.fromRGB(170, 60, 220), duration, 0.85)
		return
	end
	-- Stun: stars spinning over the head
	local stars = {}
	for i = 1, 3 do
		stars[i] = part({
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 0.55,
			Color = Color3.fromRGB(255, 230, 90),
		})
	end
	follow(model, duration, function()
		local h = headOf(model)
		if not h then
			return
		end
		for i, star in stars do
			local angle = os.clock() * 6 + i * math.pi * 2 / 3
			star.CFrame = CFrame.new(h.Position + Vector3.new(math.cos(angle) * 1.3, 1.4, math.sin(angle) * 1.3))
		end
	end, function()
		for _, star in stars do
			star:Destroy()
		end
	end)
end

handlers.UltCast = function(data)
	local root = rootOf(data.model)
	if not root then
		return
	end
	ring(root.Position - Vector3.new(0, 2.8, 0), data.color, 12, 0.5)
	Particles.burst(root.Position, "Stars", data.color, 2)
	flash(root.Position, data.color, 30, 0.4)
	highlight(data.model, data.color, 0.6, 0.5)
	Sounds.play("Ultimate", root.Position)
	if data.model == player.Character then
		CameraShake.shake(0.5)
	end
end

---------------------------------------------------------------------------
-- Reveal (Theeb): red pulse for the revealing team + outlines through walls
---------------------------------------------------------------------------

local overlay

handlers.Reveal = function(data)
	if data.team ~= myTeam() or not overlay then
		return
	end
	overlay.BackgroundTransparency = 0.6
	TweenService:Create(overlay, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
	Sounds.play("Magic", nil, 0.6)
end

local revealHighlights = {}

local function teamOf(model: Model): string?
	local owner = Players:GetPlayerFromCharacter(model)
	if owner then
		return owner.Team and owner.Team.Name
	end
	return model:GetAttribute("KafuTeam")
end

local function unitModels()
	local list = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(list, other.Character)
		end
	end
	local dummies = Workspace:FindFirstChild("KafuDummies")
	if dummies then
		for _, dummy in dummies:GetChildren() do
			table.insert(list, dummy)
		end
	end
	return list
end

local function updateReveals()
	local now = Workspace:GetServerTimeNow()
	local seen = {}
	for _, model in unitModels() do
		local revealed = (model:GetAttribute("RevealedUntil") or 0) > now
		if revealed and teamOf(model) ~= myTeam() then
			seen[model] = true
			if not revealHighlights[model] or not revealHighlights[model].Parent then
				local h = Instance.new("Highlight")
				h.FillColor = Color3.fromRGB(255, 60, 60)
				h.OutlineColor = Color3.fromRGB(255, 200, 200)
				h.FillTransparency = 0.5
				h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				h.Parent = model
				revealHighlights[model] = h
			end
		end
	end
	for model, h in revealHighlights do
		if not seen[model] then
			h:Destroy()
			revealHighlights[model] = nil
		end
	end
end

---------------------------------------------------------------------------
-- Healing "+" popups (pure client: watches health going up)
---------------------------------------------------------------------------

local watched = setmetatable({}, { __mode = "k" })

local function healPopup(model: Model, amount: number)
	local head = headOf(model)
	if not head then
		return
	end
	Particles.burst(head.Position, "Heal", nil, 0.8)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(60, 30)
	billboard.StudsOffset = Vector3.new((math.random() - 0.5) * 2, 2, 0)
	billboard.AlwaysOnTop = false
	billboard.Adornee = head
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Text = "+" .. math.floor(amount)
	text.TextScaled = true
	text.Font = Enum.Font.GothamBold
	text.TextColor3 = Color3.fromRGB(110, 255, 140)
	text.TextStrokeTransparency = 0.4
	text.Parent = billboard
	billboard.Parent = folder
	TweenService:Create(billboard, TweenInfo.new(0.8), { StudsOffset = billboard.StudsOffset + Vector3.new(0, 2.5, 0) }):Play()
	TweenService:Create(text, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(billboard, 0.85)
end

local function watchHealth(model: Model)
	if watched[model] then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") or model:WaitForChild("Humanoid", 5)
	if not humanoid then
		return
	end
	watched[model] = true
	local last = humanoid.Health
	local pending = 0
	local lastPopup = 0
	local watchStarted = os.clock()
	humanoid.HealthChanged:Connect(function(health)
		local delta = health - last
		last = health
		-- Skip the jump to full health right after spawning
		if delta > 0.5 and os.clock() - watchStarted > 1.5 then
			pending += delta
			if os.clock() - lastPopup > 0.45 and pending >= 3 then
				lastPopup = os.clock()
				healPopup(model, pending)
				pending = 0
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function Effects.start()
	CameraShake.start()

	local gui = Instance.new("ScreenGui")
	gui.Name = "KafuScreenFx"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1
	gui.Parent = player:WaitForChild("PlayerGui")
	overlay = Instance.new("Frame")
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.fromRGB(255, 40, 40)
	overlay.BackgroundTransparency = 1
	overlay.BorderSizePixel = 0
	overlay.Parent = gui

	Remotes.get("Effect").OnClientEvent:Connect(function(name, data)
		local handler = handlers[name]
		if handler and data then
			local ok, err = pcall(handler, data)
			if not ok then
				warn("[KAFU] effect error", name, err)
			end
		end
	end)

	-- Watch health on every character and dummy for heal popups
	local function onCharacter(character)
		task.spawn(watchHealth, character)
	end
	local function onPlayer(other: Player)
		if other.Character then
			onCharacter(other.Character)
		end
		other.CharacterAdded:Connect(onCharacter)
	end
	for _, other in Players:GetPlayers() do
		onPlayer(other)
	end
	Players.PlayerAdded:Connect(onPlayer)
	task.spawn(function()
		local dummies = Workspace:WaitForChild("KafuDummies", 30)
		if not dummies then
			return
		end
		for _, dummy in dummies:GetChildren() do
			task.spawn(watchHealth, dummy)
		end
		dummies.ChildAdded:Connect(function(dummy)
			task.spawn(watchHealth, dummy)
		end)
	end)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.2 then
			return
		end
		accumulator = 0
		updateReveals()
	end)

	-- Spin health packs (client-side only, purely visual)
	RunService.RenderStepped:Connect(function(dt)
		local map = Workspace:FindFirstChild("Diriyah")
		local packs = map and map:FindFirstChild("HealthPacks")
		if not packs then
			return
		end
		for _, pack in packs:GetChildren() do
			if pack:GetAttribute("Spin") then
				pack.CFrame *= CFrame.Angles(0, dt * 2, 0)
			end
		end
	end)
end

return Effects
