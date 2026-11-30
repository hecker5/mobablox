-- Client-side visual effects for abilities, plus enemy reveal outlines.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local Effects = {}

local player = Players.LocalPlayer

local folder = Instance.new("Folder")
folder.Name = "KafuClientEffects"
folder.Parent = Workspace

local CYLINDER_UP = CFrame.Angles(0, 0, math.rad(90))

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

local handlers = {}

handlers.Slash = function(data)
	local count = 7
	local arc = math.rad(math.min(data.arc or 90, 160))
	local base = CFrame.lookAt(data.origin, data.origin + data.direction)
	local radius = (data.range or 8) * 0.75
	for i = 0, count - 1 do
		local angle = -arc / 2 + arc * i / (count - 1)
		local cf = base * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -radius)
		local slice = part({
			Size = Vector3.new(radius * arc / count + 0.4, 0.15, 0.5),
			CFrame = cf * CFrame.Angles(0, 0, math.rad(15)),
			Color = data.color,
			Transparency = 0.2,
		})
		fade(slice, 0.18)
	end
end

handlers.Flame = function(data)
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
end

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
	fade(beam, 0.08)
	local spark = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 0.6,
		CFrame = CFrame.new(to),
		Color = data.color,
	})
	fade(spark, 0.12)
end

handlers.Explosion = function(data)
	local ball = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one,
		CFrame = CFrame.new(data.position),
		Color = data.color,
		Transparency = 0.2,
	})
	local size = (data.radius or 5) * 2
	fade(ball, 0.35, { Size = Vector3.one * size })
end

handlers.Shockwave = function(data)
	local ring = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 2, 2),
		CFrame = CFrame.new(data.position + Vector3.new(0, 0.3, 0)) * CYLINDER_UP,
		Color = data.color,
		Transparency = 0.2,
	})
	local size = (data.radius or 10) * 2
	fade(ring, 0.45, { Size = Vector3.new(0.4, size, size) })
end

local function areaPart(data)
	local radius = data.radius or 10
	return part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, radius * 2, radius * 2),
		CFrame = CFrame.new(data.position) * CYLINDER_UP,
		Color = data.color,
		Transparency = 0.75,
	})
end

handlers.Area = function(data)
	local style = data.style
	if style == "Shockwave" or style == "Burst" then
		handlers.Shockwave(data)
		handlers.Explosion({ position = data.position, radius = (data.radius or 10) * 0.5, color = data.color })
		return
	end
	local disc = areaPart(data)
	local duration = data.duration or 1
	local follow = data.follow
	local started = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - started
		if elapsed > duration or not disc.Parent then
			connection:Disconnect()
			disc:Destroy()
			return
		end
		local center = data.position
		local root = rootOf(follow)
		if root then
			center = root.Position - Vector3.new(0, 2.8, 0)
		end
		local spin = if style == "Spin" then elapsed * 20 else elapsed
		disc.CFrame = CFrame.new(center + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, spin, 0) * CYLINDER_UP
		disc.Transparency = 0.6 + 0.2 * math.sin(elapsed * 10)
		if style == "Barrage" and math.random() < 0.35 then
			local offset = Vector3.new((math.random() - 0.5) * 2, 0, (math.random() - 0.5) * 2) * (data.radius or 10)
			handlers.Explosion({ position = center + offset, radius = 2.5, color = data.color })
		end
	end)
end

handlers.Dash = function(data)
	local root = rootOf(data.model)
	if not root then
		return
	end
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
	Debris:AddItem(trail, (data.duration or 0.3) + 0.4)
	Debris:AddItem(a0, (data.duration or 0.3) + 0.4)
	Debris:AddItem(a1, (data.duration or 0.3) + 0.4)
end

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
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Color = ColorSequence.new(data.color)
	beam.LightEmission = 1
	beam.Width0 = 0.6
	beam.Width1 = 0.9
	beam.FaceCamera = true
	beam.Transparency = NumberSequence.new(0.2)
	beam.Parent = holder
	holder.Parent = folder
	holder.Destroying:Connect(function()
		a0:Destroy()
		a1:Destroy()
	end)
	beams[owner] = holder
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

handlers.Buff = function(data)
	highlight(data.model, data.color, math.min(data.duration or 1, 8), 0.75)
end

handlers.ShieldBreak = function(data)
	local root = rootOf(data.model)
	if root then
		handlers.Explosion({ position = root.Position + root.CFrame.LookVector * 3, radius = 5, color = Color3.fromRGB(200, 230, 255) })
	end
end

handlers.Status = function(data)
	local root = rootOf(data.model)
	if not root then
		return
	end
	local color = if data.kind == "Stun" then Color3.fromRGB(255, 230, 90) else Color3.fromRGB(190, 60, 255)
	local marker = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 1.1,
		CFrame = root.CFrame + Vector3.new(0, 4.2, 0),
		Color = color,
		Transparency = 0.1,
	})
	local started = os.clock()
	local duration = data.duration or 1
	local connection
	connection = RunService.RenderStepped:Connect(function()
		if os.clock() - started > duration or not root.Parent then
			connection:Disconnect()
			marker:Destroy()
			return
		end
		marker.CFrame = CFrame.new(root.Position + Vector3.new(0, 4.2 + math.sin(os.clock() * 6) * 0.2, 0))
	end)
end

---------------------------------------------------------------------------
-- Reveal outlines (Theeb's ult and traps): enemies glow through walls
---------------------------------------------------------------------------

local revealHighlights = {}

local function myTeam(): string?
	return player.Team and player.Team.Name
end

local function teamOf(model: Model): string?
	local owner = Players:GetPlayerFromCharacter(model)
	if owner then
		return owner.Team and owner.Team.Name
	end
	return model:GetAttribute("KafuTeam")
end

local function updateReveals()
	local now = Workspace:GetServerTimeNow()
	local seen = {}
	local candidates = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(candidates, other.Character)
		end
	end
	local dummies = Workspace:FindFirstChild("KafuDummies")
	if dummies then
		for _, dummy in dummies:GetChildren() do
			table.insert(candidates, dummy)
		end
	end
	for _, model in candidates do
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

function Effects.start()
	Remotes.get("Effect").OnClientEvent:Connect(function(name, data)
		local handler = handlers[name]
		if handler and data then
			local ok, err = pcall(handler, data)
			if not ok then
				warn("[KAFU] effect error", name, err)
			end
		end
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
