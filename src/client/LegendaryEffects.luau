-- Effects for Dirgham, Sakhr, Ghaith and Reem (dome, rock wall, storm, revive...).
-- Effects.luau calls LegendaryEffects.register() and passes its helper functions in.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local LegendaryEffects = {}

local player = Players.LocalPlayer
local CYLINDER_UP = CFrame.Angles(0, 0, math.rad(90))
local WHITE = Color3.new(1, 1, 1)
local ROCK = Color3.fromRGB(130, 100, 80)
local EMBER = Color3.fromRGB(255, 130, 50)

function LegendaryEffects.register(handlers, areaStyles, buffKinds, h)
	local part, fade, ring, flash, follow, highlight = h.part, h.fade, h.ring, h.flash, h.follow, h.highlight
	local rootOf = h.rootOf
	local Particles, Sounds, CameraShake = h.Particles, h.Sounds, h.CameraShake

	-- Branching lightning bolt from the sky to a point
	local function lightning(target: Vector3, color: Color3, height: number?)
		local top = target + Vector3.new((math.random() - 0.5) * 6, height or 45, (math.random() - 0.5) * 6)
		local previous = top
		local segments = 9
		for i = 1, segments do
			local point = top:Lerp(target, i / segments)
			if i < segments then
				point += Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 4
			end
			local length = (point - previous).Magnitude
			local bolt = part({
				Size = Vector3.new(0.45, 0.45, length),
				CFrame = CFrame.lookAt((previous + point) / 2, point),
				Color = if i % 2 == 0 then WHITE else color,
			})
			fade(bolt, 0.25)
			-- Small side branches
			if i > 2 and i < segments and math.random() < 0.4 then
				local branchEnd = point + Vector3.new(math.random() - 0.5, -0.6, math.random() - 0.5) * 6
				local branch = part({
					Size = Vector3.new(0.2, 0.2, (branchEnd - point).Magnitude),
					CFrame = CFrame.lookAt((point + branchEnd) / 2, branchEnd),
					Color = color,
				})
				fade(branch, 0.2)
			end
			previous = point
		end
		flash(target, WHITE, 30, 0.25)
		Particles.burst(target, "Sparks", color, 1.2)
		ring(target - Vector3.new(0, 2.5, 0), color, 5, 0.3)
	end

	-------------------------------------------------------------------
	-- Shared hits
	-------------------------------------------------------------------

	handlers.HealHit = function(data)
		Particles.burst(data.position, "Heal", nil, 1.2)
		local ball = part({ Shape = Enum.PartType.Ball, Size = Vector3.one, CFrame = CFrame.new(data.position), Color = Color3.fromRGB(130, 255, 160) })
		fade(ball, 0.3, { Size = Vector3.one * 4 })
	end

	handlers.Strike = function(data)
		lightning(data.position, Color3.fromRGB(170, 220, 255))
		Sounds.play("Thunder", data.position)
		CameraShake.shake(0.4, data.position, 40)
	end

	handlers.Erupt = function(data)
		local center = data.position
		local radius = data.radius or 8
		for i = 1, 10 do
			local angle = i / 10 * math.pi * 2
			local distance = radius * (0.3 + math.random() * 0.7)
			local base = center + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
			local spike = part({
				Size = Vector3.new(1.2, 0.2, 1.2),
				CFrame = CFrame.new(base) * CFrame.Angles(math.random() * 0.5, math.random() * 6, math.random() * 0.5),
				Color = ROCK,
				Material = Enum.Material.Slate,
			})
			local height = 2 + math.random() * 3
			TweenService:Create(spike, TweenInfo.new(0.15, Enum.EasingStyle.Back), {
				Size = Vector3.new(1.2, height, 1.2),
				CFrame = spike.CFrame * CFrame.new(0, height / 2, 0),
			}):Play()
			task.delay(0.7, function()
				fade(spike, 0.4, { CFrame = spike.CFrame * CFrame.new(0, -height / 2, 0) })
			end)
		end
		ring(center, EMBER, radius, 0.4)
		Particles.burst(center + Vector3.new(0, 0.5, 0), "Dust", nil, 1.2)
		Sounds.play("Rock", center)
		CameraShake.shake(0.6, center, 40)
	end

	-------------------------------------------------------------------
	-- Dirgham
	-------------------------------------------------------------------

	handlers.DomeUp = function(data)
		local radius = data.radius or 11
		local position = data.position
		-- Rings that ripple across the dome and a lion sigil on the ground
		local sigil = {
			part({ Size = Vector3.new(radius * 1.3, 0.08, radius * 1.3), Color = data.color, Transparency = 0.6 }),
			part({ Size = Vector3.new(radius * 1.3, 0.08, radius * 1.3), Color = WHITE, Transparency = 0.8 }),
		}
		local shell = part({
			Shape = Enum.PartType.Ball,
			Size = Vector3.one,
			CFrame = CFrame.new(position),
			Color = data.color,
			Material = Enum.Material.Neon,
			Transparency = 0.6,
		})
		fade(shell, 0.4, { Size = Vector3.one * radius * 2.1 })
		local started = os.clock()
		local duration = data.duration or 4
		task.spawn(function()
			while os.clock() - started < duration and (not data.part or data.part.Parent) do
				local elapsed = os.clock() - started
				for i, piece in sigil do
					piece.CFrame = CFrame.new(position + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, elapsed * (if i == 1 then 0.8 else -0.8) + i * 0.78, 0)
				end
				task.wait()
			end
			for _, piece in sigil do
				fade(piece, 0.3)
			end
			if data.part == nil or data.part.Parent == nil then
				Particles.burst(position + Vector3.new(0, radius * 0.5, 0), "Sparks", data.color, 2)
			end
		end)
		Particles.burst(position + Vector3.new(0, 2, 0), "Stars", data.color, 2)
		Sounds.play("Magic", position, 0.6)
	end

	handlers.Roar = function(data)
		local base = CFrame.lookAt(data.origin, data.origin + data.direction)
		for wave = 0, 3 do
			task.delay(wave * 0.08, function()
				local arc = part({
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(0.3, 2, 2),
					CFrame = base * CFrame.new(0, 0, -2 - wave * 2) * CFrame.Angles(0, math.rad(90), 0),
					Color = if wave % 2 == 0 then data.color else WHITE,
					Material = Enum.Material.ForceField,
					Transparency = 0,
				})
				fade(arc, 0.45, {
					Size = Vector3.new(0.3, 10 + wave * 4, 10 + wave * 4),
					CFrame = base * CFrame.new(0, 0, -(data.range or 20) * (0.5 + wave * 0.15)) * CFrame.Angles(0, math.rad(90), 0),
				})
			end)
		end
		Particles.burst(data.origin + data.direction * 3, "Dust", nil, 1)
		Sounds.play("Roar", data.origin)
		CameraShake.shake(0.9, data.origin, 50)
	end

	handlers.Rage = function(data)
		local model = data.model
		local root = rootOf(model)
		if not root then
			return
		end
		local duration = data.duration or 8
		Particles.attach(root, "Fire", nil, duration, 40)
		Particles.attach(root, "Embers", data.color, duration, 30)
		highlight(model, data.color, duration, 0.75)
		local aura = part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.2, 10, 10),
			Color = data.color,
			Transparency = 0.5,
		})
		follow(model, duration, function(r, elapsed)
			aura.CFrame = CFrame.new(r.Position - Vector3.new(0, 3.6, 0)) * CFrame.Angles(0, elapsed * 3, 0) * CYLINDER_UP
			aura.Transparency = 0.45 + 0.2 * math.sin(elapsed * 10)
		end, function()
			fade(aura, 0.4)
		end)
		ring(root.Position - Vector3.new(0, 2.8, 0), data.color, 16, 0.6, 0.8)
		Particles.burst(root.Position, "Fire", nil, 2)
		flash(root.Position, data.color, 40, 0.6)
		Sounds.play("Roar", root.Position, 0.8)
		CameraShake.shake(1.2, root.Position, 60)
	end

	-------------------------------------------------------------------
	-- Sakhr
	-------------------------------------------------------------------

	handlers.WallUp = function(data)
		local wall = data.part
		local position = data.position
		local size = data.size or Vector3.new(16, 9, 2.5)
		-- The wall rises out of the ground (locally animated; the real wall is already there)
		if wall and wall.Parent then
			local final = wall.CFrame
			wall.CFrame = final * CFrame.new(0, -size.Y, 0)
			TweenService:Create(wall, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = final }):Play()
			-- Glowing cracks on the wall
			for i = 1, 3 do
				local crack = part({
					Size = Vector3.new(0.25, size.Y * (0.4 + math.random() * 0.4), 0.1),
					Color = EMBER,
				})
				local offset = CFrame.new((i - 2) * size.X * 0.3, 0, -size.Z / 2 - 0.06) * CFrame.Angles(0, 0, math.rad((math.random() - 0.5) * 50))
				task.spawn(function()
					while wall.Parent do
						crack.CFrame = wall.CFrame * offset
						task.wait()
					end
					fade(crack, 0.3)
				end)
			end
		end
		Particles.burst(position + Vector3.new(0, 1, 0), "Dust", nil, 2)
		ring(position, EMBER, size.X / 2, 0.4)
		Sounds.play("Rock", position)
		CameraShake.shake(0.7, position, 45)
	end

	-- Mountain Prison: pillars rising one after another in a circle
	areaStyles.Prison = function(data)
		local center = data.position
		local radius = data.radius or 12
		local count = 14
		local pillars = {}
		for i = 1, count do
			task.delay(i * 0.025, function()
				local angle = i / count * math.pi * 2
				local base = center + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
				local height = 9 + math.random() * 4
				local pillar = part({
					Size = Vector3.new(2.4, 0.5, 2.4),
					CFrame = CFrame.new(base) * CFrame.Angles(0, -angle, math.rad((math.random() - 0.5) * 10)),
					Color = ROCK,
					Material = Enum.Material.Slate,
				})
				table.insert(pillars, pillar)
				TweenService:Create(pillar, TweenInfo.new(0.18, Enum.EasingStyle.Back), {
					Size = Vector3.new(2.4, height, 2.4),
					CFrame = pillar.CFrame * CFrame.new(0, height / 2, 0),
				}):Play()
				Particles.burst(base, "Dust", nil, 0.4)
			end)
		end
		-- Glowing cracks across the ground
		for i = 1, 6 do
			local angle = i / 6 * math.pi * 2
			local crack = part({
				Size = Vector3.new(0.3, 0.1, radius),
				CFrame = CFrame.new(center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius / 2 + Vector3.new(0, 0.1, 0))
					* CFrame.Angles(0, -angle + math.pi / 2, 0),
				Color = EMBER,
			})
			task.delay(2.5, function()
				fade(crack, 0.5)
			end)
		end
		task.delay(2.6, function()
			for _, pillar in pillars do
				fade(pillar, 0.5, { CFrame = pillar.CFrame * CFrame.new(0, -4, 0) })
			end
		end)
		flash(center, EMBER, 40, 0.5)
		Sounds.play("Rock", center, 0.8)
		Sounds.play("Explosion", center, 0.5)
		CameraShake.shake(1.4, center, 70)
	end

	-------------------------------------------------------------------
	-- Ghaith
	-------------------------------------------------------------------

	local function rainCloud(data, dark: boolean)
		local center = data.position
		local radius = data.radius or 9
		local duration = data.duration or 4
		local height = if dark then 26 else 14
		local cloud = {}
		local puffs = if dark then 22 else 9
		for i = 1, puffs do
			local angle = math.random() * math.pi * 2
			local distance = math.random() * radius * 0.85
			local size = (if dark then 9 else 5) + math.random() * 4
			cloud[i] = part({
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * size,
				CFrame = CFrame.new(center + Vector3.new(math.cos(angle) * distance, height + math.random() * 2, math.sin(angle) * distance)),
				Color = if dark then Color3.fromRGB(55, 60, 75) else Color3.fromRGB(200, 215, 230),
				Material = Enum.Material.SmoothPlastic,
				Transparency = 1,
			})
			TweenService:Create(cloud[i], TweenInfo.new(0.5), { Transparency = if dark then 0.15 else 0.35 }):Play()
		end
		-- Rain falling from the cloud
		local rainHolder = part({
			Size = Vector3.new(radius * 1.8, 0.2, radius * 1.8),
			CFrame = CFrame.new(center + Vector3.new(0, height - 1, 0)),
			Transparency = 1,
		})
		local rain = Instance.new("ParticleEmitter")
		rain.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		rain.Color = ColorSequence.new(Color3.fromRGB(170, 220, 255))
		rain.LightEmission = 0.6
		rain.Size = NumberSequence.new(0.15)
		rain.Squash = NumberSequence.new(-2.5)
		rain.Lifetime = NumberRange.new(0.6, 0.9)
		rain.Speed = NumberRange.new(30, 40)
		rain.Rate = if dark then 500 else 160
		rain.EmissionDirection = Enum.NormalId.Bottom
		rain.SpreadAngle = Vector2.new(4, 4)
		rain.Parent = rainHolder
		local disc = part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.2, radius * 2, radius * 2),
			CFrame = CFrame.new(center + Vector3.new(0, 0.2, 0)) * CYLINDER_UP,
			Color = Color3.fromRGB(120, 230, 170),
			Transparency = 0.75,
		})
		task.delay(duration, function()
			rain.Enabled = false
			for _, puff in cloud do
				fade(puff, 0.8)
			end
			fade(disc, 0.5)
			Debris:AddItem(rainHolder, 1.2)
		end)
		return cloud
	end

	areaStyles.Cloud = function(data)
		rainCloud(data, false)
		Particles.burst(data.position + Vector3.new(0, 1, 0), "Heal", nil, 1.5)
		Sounds.play("Water", data.position)
	end

	areaStyles.Storm = function(data)
		rainCloud(data, true)
		local duration = data.duration or 6
		local center = data.position
		-- Ambient lightning flashes inside the storm
		task.spawn(function()
			local started = os.clock()
			while os.clock() - started < duration do
				local angle = math.random() * math.pi * 2
				local spot = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * math.random() * (data.radius or 30)
				lightning(spot, Color3.fromRGB(150, 200, 255), 28)
				if math.random() < 0.5 then
					Sounds.play("Thunder", spot, 0.7)
				end
				task.wait(0.35 + math.random() * 0.4)
			end
		end)
		-- Darken the screen a little for players inside the storm
		local character = player.Character
		local root = rootOf(character)
		if root and (root.Position - center).Magnitude < (data.radius or 30) then
			CameraShake.shake(0.5)
		end
		ring(center, Color3.fromRGB(90, 190, 255), data.radius or 30, 0.8, 0.6)
		Sounds.play("Ultimate", center, 0.6)
	end

	buffKinds.Cleanse = function(data)
		local root = rootOf(data.model)
		if not root then
			return
		end
		-- A splash of water that washes everything off
		local splash = part({
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 2,
			CFrame = root.CFrame,
			Color = Color3.fromRGB(120, 200, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.2,
		})
		fade(splash, 0.45, { Size = Vector3.one * 9 })
		Particles.burst(root.Position, "Heal", nil, 2)
		Particles.burst(root.Position, "Stars", Color3.fromRGB(120, 200, 255), 1.2)
		highlight(data.model, Color3.fromRGB(120, 200, 255), 0.8, 0.5)
		Sounds.play("Water", root.Position, 1.2)
	end

	-------------------------------------------------------------------
	-- Reem
	-------------------------------------------------------------------

	buffKinds.Immortal = function(data)
		local model = data.model
		local root = rootOf(model)
		if not root then
			return
		end
		local duration = data.duration or 3
		local gold = Color3.fromRGB(255, 215, 110)
		-- Golden guardian wings around the ally
		local wings = {}
		for i, side in { -1, 1 } do
			wings[i] = { side = side, part = part({ Size = Vector3.new(4, 0.15, 2.2), Color = gold, Transparency = 0.3 }) }
		end
		follow(model, duration, function(r, elapsed)
			local flap = math.sin(elapsed * 6) * 0.2
			for _, wing in wings do
				wing.part.CFrame = r.CFrame
					* CFrame.new(wing.side * 2.2, 1.2, 0.8)
					* CFrame.Angles(0, wing.side * math.rad(-25), wing.side * (math.rad(30) + flap))
			end
		end, function()
			for _, wing in wings do
				fade(wing.part, 0.4)
			end
		end)
		highlight(model, gold, duration, 0.55)
		Particles.attach(root, "Stars", gold, duration, 20)
		Sounds.play("Magic", root.Position, 0.9)
	end

	handlers.Revive = function(data)
		local position = data.position
		local color = data.color or Color3.fromRGB(140, 255, 170)
		if data.single then
			-- A revived ally appears in a column of light
			local column = part({
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(30, 4, 4),
				CFrame = CFrame.new(position + Vector3.new(0, 13, 0)) * CYLINDER_UP,
				Color = color,
				Transparency = 0.3,
			})
			fade(column, 0.8, { Size = Vector3.new(30, 0.5, 0.5) })
			Particles.burst(position, "Heal", nil, 2)
			return
		end
		local radius = data.radius or 18
		local pillar = part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(90, 6, 6),
			CFrame = CFrame.new(position + Vector3.new(0, 42, 0)) * CYLINDER_UP,
			Color = color,
			Transparency = 0.25,
		})
		fade(pillar, 1.4, { Size = Vector3.new(90, 14, 14) })
		ring(position - Vector3.new(0, 2.8, 0), color, radius, 0.8, 0.5)
		ring(position - Vector3.new(0, 2.8, 0), WHITE, radius * 0.6, 0.6, 0.3)
		-- Glowing butterflies rising
		for i = 1, 14 do
			local angle = math.random() * math.pi * 2
			local start = position + Vector3.new(math.cos(angle), -2, math.sin(angle)) * math.random() * radius
			local butterfly = part({
				Size = Vector3.new(0.7, 0.05, 0.5),
				CFrame = CFrame.new(start) * CFrame.Angles(0, angle, 0),
				Color = if i % 2 == 0 then color else Color3.fromRGB(255, 230, 140),
			})
			fade(butterfly, 1.6 + math.random(), {
				CFrame = CFrame.new(start + Vector3.new((math.random() - 0.5) * 6, 14 + math.random() * 8, (math.random() - 0.5) * 6))
					* CFrame.Angles(math.random() * 2, angle + math.random() * 3, math.random() * 2),
			})
		end
		Particles.burst(position, "Heal", nil, 3)
		Particles.burst(position, "Stars", color, 2.5)
		flash(position, color, 60, 1)
		Sounds.play("Revive", position)
		if (data.revived or 0) > 0 then
			Sounds.play("Ultimate", position, 1.4)
		end
	end

end

return LegendaryEffects
