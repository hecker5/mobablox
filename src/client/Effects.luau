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
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Sounds = require(Shared.Sounds)

local CameraShake = require(script.Parent.CameraShake)
local LegendaryEffects = require(script.Parent.LegendaryEffects)
local Particles = require(script.Parent.Particles)
local ScopeUI = require(script.Parent.ScopeUI)
local WeaponAnimator = require(script.Parent.WeaponAnimator)

local Effects = {}

local player = Players.LocalPlayer

local folder = Instance.new("Folder")
folder.Name = "KafuClientEffects"
folder.Parent = Workspace

local CYLINDER_UP = CFrame.Angles(0, 0, math.rad(90))
local WHITE = Color3.new(1, 1, 1)
local overlay -- full-screen color flash (created in Effects.start)
local areaStyles = {} -- extra Area visuals registered by LegendaryEffects
local buffKinds = {} -- extra Buff visuals registered by LegendaryEffects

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

local ARC_TILT = {
	SlashRight = 18,
	SlashLeft = -18,
	Overhead = 90,
	Sweep = 6,
	KatanaRight = 12,
	KatanaLeft = -12,
	ScytheReap = 4,
	GreatCleave = 55,
	HammerSlam = 90,
}
-- Arcs that run left-to-right (the others run right-to-left)
local REVERSE_ARC = { SlashLeft = true, KatanaLeft = true }

-- A glowing crescent: a white-hot core inside a wider band of the hero's color,
-- revealed in the direction of the swing.
local function crescent(data, scale: number)
	local arcDeg = math.min(data.arc or 90, 170)
	local arc = math.rad(arcDeg)
	local tilt = math.rad(ARC_TILT[data.style or ""] or 15)
	local reverse = REVERSE_ARC[data.style or ""] == true
	local base = CFrame.lookAt(data.origin, data.origin + data.direction) * CFrame.Angles(0, 0, tilt)
	local radius = (data.range or 8) * 0.7 * scale
	local segments = 14
	local length = radius * arc / segments * 1.3
	for i = 0, segments - 1 do
		local frac = i / (segments - 1)
		local angle = -arc / 2 + arc * (if reverse then 1 - frac else frac)
		local width = math.sin(frac * math.pi)
		local cf = base * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -radius)
		task.delay(frac * 0.06, function()
			local outer = part({
				Size = Vector3.new(length, 0.08, (0.35 + 1.3 * width) * scale),
				CFrame = cf,
				Color = data.color,
				Transparency = 0.3,
			})
			fade(outer, 0.3, { Size = outer.Size * Vector3.new(1.1, 1, 0.15), CFrame = cf * CFrame.new(0, 0, -0.8) })
			local core = part({
				Size = Vector3.new(length, 0.1, (0.12 + 0.4 * width) * scale),
				CFrame = cf * CFrame.new(0, 0, -0.15),
				Color = WHITE,
				Transparency = 0.05,
			})
			fade(core, 0.16)
		end)
	end
	local tip = (base * CFrame.Angles(0, if reverse then -arc / 2 else arc / 2, 0) * CFrame.new(0, 0, -radius)).Position
	task.delay(0.06, function()
		Particles.burst(tip, "Sparks", data.color, 0.5 * scale)
	end)
end

local function thrustLine(data, scale: number)
	local length = (data.range or 10) * scale
	local base = CFrame.lookAt(data.origin, data.origin + data.direction) * CFrame.new(0, -0.3, 0)
	local line = part({
		Size = Vector3.new(0.5 * scale, 0.5 * scale, length),
		CFrame = base * CFrame.new(0, 0, -length / 2),
		Color = data.color,
		Transparency = 0.25,
	})
	fade(line, 0.22, { Size = Vector3.new(0.05, 0.05, length * 1.25) })
	local core = part({
		Size = Vector3.new(0.18, 0.18, length),
		CFrame = base * CFrame.new(0, 0, -length / 2),
		Color = WHITE,
	})
	fade(core, 0.14)
	-- Shock ring at the tip, facing the thrust direction
	local ring = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, 1, 1),
		CFrame = base * CFrame.new(0, 0, -length) * CFrame.Angles(0, math.rad(90), 0),
		Color = data.color,
		Transparency = 0.1,
	})
	fade(ring, 0.25, { Size = Vector3.new(0.2, 4 * scale, 4 * scale) })
end

local SWING_SOUNDS = {
	Overhead = "Heavy",
	Thrust = "Thrust",
	Stab = "Thrust",
	Bash = "Heavy",
	SpearThrust = "Thrust",
	KatanaThrust = "Thrust",
	GreatCleave = "Heavy",
	HammerSlam = "Heavy",
	StoneJabRight = "Whoosh",
	StoneJabLeft = "Whoosh",
}
-- Swings drawn as a straight line instead of an arc
local THRUST_STYLES = { Thrust = true, Stab = true, SpearThrust = true, KatanaThrust = true }
-- Punches: no arc at all
local FIST_STYLES = { PunchRight = true, PunchLeft = true, StoneJabRight = true, StoneJabLeft = true }

local handlers = {}

local function safe(label: string, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		warn("[KAFU] effect step failed:", label, err)
	end
end

-- Plays a whole swing: animation, sound and the glowing arc at the moment the
-- blade strikes. Used for the server's Swing effect and for the local player's
-- own melee swings (which start right away, before the server answers).
function Effects.playSwing(data)
	local scale = if data.crit then 1.35 elseif data.heavy then 1.2 else 1
	local style = WeaponAnimator.Styles[data.style or ""]
	-- Visuals first, each step on its own so one problem never hides the rest
	if data.origin and data.direction then
		local delay = if style and style.active then style.active[1] * style.duration
			elseif data.style == "Overhead" then 0.2
			else 0.05
		task.delay(delay, function()
			if THRUST_STYLES[data.style] then
				safe("thrust", thrustLine, data, scale)
			elseif not FIST_STYLES[data.style] then
				safe("crescent", crescent, data, scale)
			end
		end)
	end
	safe("animation", WeaponAnimator.play, data.model, data.style, data.color)
	local soundDelay = if style and style.active then style.active[1] * style.duration * 0.8 else 0
	task.delay(soundDelay, function()
		safe("sound", Sounds.play, SWING_SOUNDS[data.style] or "Slash", data.origin)
	end)
	for _, position in data.hits or {} do
		safe("hit", function()
			Particles.burst(position, "Sparks", data.color)
			flash(position, data.color, 8, 0.15)
		end)
	end
	if data.hits and #data.hits > 0 then
		CameraShake.shake(if data.style == "Overhead" or data.crit then 0.7 else 0.3, data.origin, 30)
	end
end

handlers.Swing = function(data)
	-- The local player's own melee swing already played when they clicked
	if data.predicted and data.model == player.Character then
		return
	end
	Effects.playSwing(data)
end

-- Called with the data of every server-confirmed melee hit by the local player
Effects.onOwnMeleeHit = nil

-- A melee blade connected: sparks where it touched, the victim flinches and flashes.
handlers.MeleeHit = function(data)
	local position = data.position
	local strength = if data.heavy or data.crit then 1.6 else 1
	safe("sparks", function()
		Particles.burst(position, "Sparks", data.color, if data.heavy then 1.3 else 0.9)
		flash(position, data.color, 10, 0.15)
		Sounds.play(if data.heavy then "Rock" else "Impact", position)
	end)
	safe("flinch", WeaponAnimator.flinch, data.target, data.from or position, strength)
	safe("flash", function()
		if data.target and data.target.Parent then
			local h = Instance.new("Highlight")
			h.FillColor = WHITE
			h.OutlineColor = WHITE
			h.FillTransparency = 0.35
			h.OutlineTransparency = 0.6
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Parent = data.target
			TweenService:Create(h, TweenInfo.new(0.14), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
			Debris:AddItem(h, 0.16)
		end
	end)
	if data.target == player.Character then
		CameraShake.shake(0.35 * strength)
	end
	if data.attacker == player.Character and Effects.onOwnMeleeHit then
		safe("own hit", Effects.onOwnMeleeHit, data)
	end
end

handlers.Anim = function(data)
	WeaponAnimator.play(data.model, data.style, data.color)
end

handlers.AnimHold = function(data)
	WeaponAnimator.hold(data.model, data.style, data.on)
end

handlers.Crit = function(data)
	local position = data.position
	Particles.burst(position, "Stars", Color3.fromRGB(255, 230, 120), 1.6)
	Particles.burst(position, "Sparks", data.color, 1.2)
	local ball = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one,
		CFrame = CFrame.new(position),
		Color = WHITE,
	})
	fade(ball, 0.25, { Size = Vector3.one * 6 })
	flash(position, Color3.fromRGB(255, 230, 150), 18, 0.25)
	local anchor = Instance.new("Attachment")
	anchor.Position = position + Vector3.new(0, 3.5, 0)
	anchor.Parent = Workspace.Terrain
	Debris:AddItem(anchor, 0.7)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(70, 40)
	billboard.Adornee = anchor
	billboard.AlwaysOnTop = true
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Text = "!!"
	text.TextScaled = true
	text.Font = Enum.Font.GothamBlack
	text.TextColor3 = Color3.fromRGB(255, 220, 80)
	text.TextStrokeTransparency = 0.2
	text.Parent = billboard
	billboard.Parent = folder
	TweenService:Create(text, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(billboard, 0.65)
	Sounds.play("Crit", position)
	CameraShake.shake(0.5, position, 35)
end

handlers.Death = function(data)
	local position = data.position
	local color = data.color or WHITE
	-- Shards flying out
	for i = 1, 10 do
		local direction = Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5).Unit
		local shard = part({
			Size = Vector3.new(0.3, 0.9, 0.3),
			CFrame = CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, 0),
			Color = if i % 2 == 0 then color else WHITE,
		})
		fade(shard, 0.6, {
			CFrame = CFrame.new(position + direction * (5 + math.random() * 5)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0),
			Size = Vector3.new(0.05, 0.2, 0.05),
		})
	end
	-- A light rises
	local glow = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 1.6,
		CFrame = CFrame.new(position),
		Color = color,
		Transparency = 0.1,
	})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 12
	light.Parent = glow
	fade(glow, 1.2, { CFrame = CFrame.new(position + Vector3.new(0, 10, 0)), Size = Vector3.one * 0.3 })
	ring(position - Vector3.new(0, 2.5, 0), color, 7, 0.5)
	Particles.burst(position, "Stars", color, 1.5)
	Sounds.play("Kill", position)
end

handlers.PerfectParry = function(data)
	local root = rootOf(data.model)
	if not root then
		return
	end
	local position = root.Position + root.CFrame.LookVector * 2
	local ringPart = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, 2, 2),
		CFrame = CFrame.lookAt(position, position + root.CFrame.LookVector) * CFrame.Angles(0, math.rad(90), 0),
		Color = WHITE,
	})
	fade(ringPart, 0.35, { Size = Vector3.new(0.2, 12, 12) })
	Particles.burst(position, "Stars", data.color, 2)
	Particles.burst(position, "Sparks", WHITE, 1.5)
	flash(position, WHITE, 25, 0.3)
	highlight(data.model, WHITE, 0.4, 0.3)
	Sounds.play("Parry", position)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(180, 40)
	billboard.StudsOffset = Vector3.new(0, 4, 0)
	billboard.AlwaysOnTop = true
	billboard.Adornee = headOf(data.model)
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Text = "صد مثالي!"
	text.TextScaled = true
	text.Font = Enum.Font.GothamBlack
	text.TextColor3 = WHITE
	text.TextStrokeColor3 = data.color
	text.TextStrokeTransparency = 0
	text.Parent = billboard
	billboard.Parent = folder
	Debris:AddItem(billboard, 1)
	if data.model == player.Character then
		CameraShake.shake(0.6)
	end
end

-- Old name kept for compatibility
handlers.Slash = function(data)
	crescent(data, 1)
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
	if data.model and data.anim then
		WeaponAnimator.play(data.model, data.anim)
	end
	if data.model == player.Character and width > 0.2 then
		-- A heavy rifle: the view tips up and settles back on target (never moves the aim)
		if ScopeUI.isScoped() then
			CameraShake.kick(0.8)
		else
			CameraShake.kick(1.6)
			CameraShake.shake(0.25)
		end
	end
end

handlers.Launch = function(data)
	if data.model and data.anim then
		WeaponAnimator.play(data.model, data.anim, data.color)
	end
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

-- Siraj's touch: a ribbon of light from his lantern to the ally he heals
handlers.Touch = function(data)
	local fromRoot, toRoot = rootOf(data.model), rootOf(data.target)
	if not fromRoot or not toRoot then
		return
	end
	local from = fromRoot.Position + Vector3.new(0, 0.8, 0)
	local to = toRoot.Position
	local length = (to - from).Magnitude
	if length > 0.5 then
		local ribbon = part({
			Size = Vector3.new(0.35, 0.35, length),
			CFrame = CFrame.lookAt((from + to) / 2, to),
			Color = Color3.fromRGB(255, 235, 180),
			Transparency = 0.15,
		})
		fade(ribbon, 0.35, { Size = Vector3.new(0.03, 0.03, length) })
	end
	ring(to - Vector3.new(0, 2.6, 0), data.color, 4.5, 0.45)
	flash(to, data.color, 14, 0.3)
	Particles.burst(to, "Heal", nil, 1.2)
	Particles.burst(to, "Stars", data.color, 0.6)
	Particles.burst(from, "Heal", nil, 0.5)
	highlight(data.target, Color3.fromRGB(255, 225, 150), 0.4, 0.6)
	Sounds.play("Magic", to, 1.3)
end

-- Siraj's ignition: each marked enemy flares up, brighter the more marks it had
handlers.Ignite = function(data)
	local position = data.position
	local marks = data.marks or 1
	local size = 1.5 + marks
	if data.from then
		local length = (position - data.from).Magnitude
		if length > 0.5 then
			local streak = part({
				Size = Vector3.new(0.12, 0.12, length),
				CFrame = CFrame.lookAt((data.from + position) / 2, position),
				Color = data.color,
				Transparency = 0.3,
			})
			fade(streak, 0.15)
		end
	end
	local burst = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one,
		CFrame = CFrame.new(position),
		Color = Color3.fromRGB(255, 240, 190),
		Transparency = 0.1,
	})
	fade(burst, 0.35, { Size = Vector3.one * size * 2, Color = data.color })
	ring(position - Vector3.new(0, 2.5, 0), data.color, size * 1.4, 0.4)
	flash(position, data.color, size * 5, 0.3)
	Particles.burst(position, "Embers", data.color, 0.5 + marks * 0.3)
	Particles.burst(position, "Sparks", data.color, 0.4 + marks * 0.2)
	Sounds.play(if data.full then "Explosion" else "Magic", position, if data.full then 1.3 else 1.5)
	if data.full then
		CameraShake.shake(0.35, position, 40)
	end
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

-- Hassad's circle of the scythe: the blade spins him round and a dark ring
-- sweeps out to the edge of the hit area.
local function reapCircle(data)
	local model = data.follow
	local duration = data.duration or 0.35
	if model then
		WeaponAnimator.spin(model, duration, data.color)
	end
	local position = data.position
	ring(position, data.color, data.radius, duration + 0.1, if data.heavy then 0.7 else 0.4)
	ring(position, Color3.fromRGB(30, 20, 40), data.radius * 0.8, duration, 0.25)
	local blade = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, data.radius * 2, data.radius * 2),
		CFrame = CFrame.new(position + Vector3.new(0, 1.6, 0)) * CYLINDER_UP,
		Color = data.color,
		Material = Enum.Material.ForceField,
		Transparency = 0.2,
	})
	fade(blade, duration + 0.1)
	for i = 1, if data.heavy then 10 else 6 do
		local angle = i / (if data.heavy then 10 else 6) * math.pi * 2
		Particles.burst(position + Vector3.new(math.cos(angle) * data.radius * 0.8, 1.5, math.sin(angle) * data.radius * 0.8), "Dark", data.color, 0.4)
	end
	Sounds.play(if data.heavy then "Heavy" else "Slash", position, if data.heavy then 0.8 else 1)
	if data.heavy then
		flash(position, data.color, data.radius * 1.5, 0.25)
		CameraShake.shake(0.4, position, 30)
	end
end

-- Hassad's poison pool: a sick green puddle that bubbles, then dries up.
local function poisonPool(data)
	local duration = data.duration or 3
	local disc = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, data.radius * 2, data.radius * 2),
		CFrame = CFrame.new(data.position + Vector3.new(0, 0.12, 0)) * CYLINDER_UP,
		Color = data.color,
		Material = Enum.Material.Neon,
		Transparency = 0.55,
	})
	local rim = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.25, data.radius * 2 + 0.6, data.radius * 2 + 0.6),
		CFrame = CFrame.new(data.position + Vector3.new(0, 0.08, 0)) * CYLINDER_UP,
		Color = Color3.fromRGB(40, 70, 30),
		Transparency = 0.35,
	})
	local started = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - started
		if elapsed > duration then
			connection:Disconnect()
			fade(disc, 0.4)
			fade(rim, 0.4)
			return
		end
		disc.Transparency = 0.5 + 0.12 * math.sin(elapsed * 6)
	end)
	for i = 0, math.floor(duration / 0.25) do
		task.delay(i * 0.25, function()
			local r = math.sqrt(math.random()) * data.radius * 0.9
			local a = math.random() * math.pi * 2
			Particles.burst(data.position + Vector3.new(math.cos(a) * r, 0.4, math.sin(a) * r), "Heal", data.color, 0.35)
		end)
	end
	Sounds.play("Water", data.position, 0.6)
end

-- Siraj's vortex: a slow spiral of light that drags everything to its glowing heart.
local function lightVortex(data)
	local duration = data.duration or 2
	local radius = data.radius or 12
	local center = data.position
	local warm = Color3.fromRGB(255, 225, 150)
	local core = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 2.4, CFrame = CFrame.new(center + Vector3.new(0, 2, 0)), Color = warm })
	local glow = Instance.new("PointLight")
	glow.Color = data.color
	glow.Range = radius * 1.4
	glow.Brightness = 2
	glow.Parent = core
	local disc = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.15, radius * 2, radius * 2),
		CFrame = CFrame.new(center + Vector3.new(0, 0.15, 0)) * CYLINDER_UP,
		Color = data.color,
		Transparency = 0.8,
	})
	local arms = {}
	for i = 1, 3 do
		for j = 1, 6 do
			table.insert(arms, {
				arm = i,
				t = j / 6,
				part = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * (0.9 - j * 0.08), Color = if j % 2 == 0 then warm else data.color, Transparency = 0.15 }),
			})
		end
	end
	local started = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - started
		if elapsed > duration then
			connection:Disconnect()
			fade(core, 0.3, { Size = Vector3.one * 6 })
			fade(disc, 0.3)
			for _, a in arms do
				fade(a.part, 0.2)
			end
			return
		end
		core.Size = Vector3.one * (2.4 + 0.4 * math.sin(elapsed * 10))
		disc.CFrame = CFrame.new(center + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, -elapsed * 2, 0) * CYLINDER_UP
		for _, a in arms do
			-- Each light runs inward along its spiral arm and starts again at the rim
			local t = (a.t + elapsed * 0.9) % 1
			local r = radius * (1 - t)
			local angle = (a.arm / 3) * math.pi * 2 + t * math.pi * 1.6 + elapsed * 2.5
			a.part.CFrame = CFrame.new(center + Vector3.new(math.cos(angle) * r, 0.8 + t * 1.2, math.sin(angle) * r))
		end
	end)
	ring(center, data.color, radius, 0.5)
	flash(center, warm, radius * 2.5, 0.35)
	Particles.burst(center + Vector3.new(0, 1, 0), "Stars", data.color, 1.5)
	Sounds.play("Ultimate", center, 1.2)
	CameraShake.shake(0.4, center, 40)
end

handlers.Area = function(data)
	local style = data.style
	if style and areaStyles[style] then
		areaStyles[style](data)
		return
	end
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
	elseif style == "Splash" then
		-- Ghaith's water ball bursting where it lands
		ring(data.position, data.color, data.radius or 5, 0.35)
		Particles.burst(data.position, "Sparks", data.color, 1.2)
		Particles.burst(data.position, "Heal", nil, 0.8)
		flash(data.position, data.color, 12, 0.2)
		Sounds.play("Water", data.position, 0.7)
		return
	elseif style == "Spin" then
		harvest(data)
		return
	elseif style == "Reap" then
		reapCircle(data)
		return
	elseif style == "PoisonPool" then
		poisonPool(data)
		return
	elseif style == "Vortex" then
		lightVortex(data)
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
	if data.spin then
		-- Barq's spinning dash: the blade circles him and lightning rings his path
		WeaponAnimator.spin(model, duration, data.color)
		for i = 0, 2 do
			task.delay(duration * i / 3, function()
				local r = rootOf(model)
				if r then
					ring(r.Position - Vector3.new(0, 1, 0), data.color, 7, 0.3, 0.3)
					Particles.burst(r.Position, "Sparks", data.color, 0.6)
				end
			end)
		end
		Sounds.play("Slash", root.Position, 1.1)
	end
end

-- Hassad's hurl: he dissolves into dark smoke and forms again where the scythe fell
handlers.ShadowTravel = function(data)
	Particles.burst(data.from, "Dark", data.color, 1.4)
	Particles.burst(data.to, "Dark", data.color, 1.4)
	ring(data.to - Vector3.new(0, 2.6, 0), data.color, 5, 0.35)
	flash(data.to, data.color, 14, 0.2)
	local beam = part({
		Size = Vector3.new(0.3, 0.3, (data.to - data.from).Magnitude),
		CFrame = CFrame.lookAt((data.from + data.to) / 2, data.to),
		Color = data.color,
		Material = Enum.Material.Neon,
		Transparency = 0.4,
	})
	fade(beam, 0.3, { Size = Vector3.new(0.05, 0.05, beam.Size.Z) })
	if data.model and data.model.Parent then
		afterimage(data.model, data.color)
	end
	Sounds.play("Whoosh", data.to, 0.7)
end

-- Hassad's plunge: rising trail, hanging cloak of smoke, the dive streak, the slam
handlers.Plunge = function(data)
	local model = data.model
	local root = rootOf(model)
	if data.phase == "rise" then
		if not root then
			return
		end
		Particles.burst(root.Position - Vector3.new(0, 2.5, 0), "Dust", nil, 0.8)
		Particles.attach(root, "Dark", data.color, data.duration or 2, 35)
		local halo = part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.2, 7, 7),
			Color = data.color,
			Transparency = 0.35,
		})
		follow(model, data.duration or 2, function(r, elapsed)
			if (model:GetAttribute("PlungeUntil") or 0) <= 0 and elapsed > 0.2 then
				halo.Transparency = 1
				return
			end
			halo.CFrame = CFrame.new(r.Position - Vector3.new(0, 3.2, 0)) * CFrame.Angles(0, elapsed * 3, 0) * CYLINDER_UP
		end, function()
			halo:Destroy()
		end)
		Sounds.play("Ultimate", root.Position, 0.8)
	elseif data.phase == "dive" then
		if root then
			handlers.Dash({ model = model, duration = 0.35, color = data.color })
		end
	elseif data.phase == "slam" then
		local position = data.position
		handlers.Shockwave({ position = position, radius = data.radius, color = data.color })
		ring(position, Color3.fromRGB(30, 20, 40), data.radius, 0.5, 0.8)
		flash(position, data.color, data.radius * 2, 0.3)
		Particles.burst(position + Vector3.new(0, 1, 0), "Dark", data.color, 2.5)
		Particles.burst(position, "Dust", nil, 1.5)
		Sounds.play("Explosion", position, 0.7)
		CameraShake.shake(0.9, position, 60)
	end
end

handlers.Float = function(data)
	local root = rootOf(data.model)
	if not root then
		return
	end
	local duration = data.duration or 2
	-- Ring of stars under the feet
	Particles.attach(root, "Stars", data.color, duration, 25)
	local stars = {}
	for i = 1, 6 do
		stars[i] = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.6, Color = data.color })
	end
	follow(data.model, duration, function(r, elapsed)
		for i, star in stars do
			local angle = elapsed * 3 + i * math.pi / 3
			star.CFrame = CFrame.new(r.Position + Vector3.new(math.cos(angle) * 2.2, -2.8, math.sin(angle) * 2.2))
		end
	end, function()
		for _, star in stars do
			fade(star, 0.3)
		end
	end)
	ring(root.Position - Vector3.new(0, 2.8, 0), data.color, 5, 0.4)
	Sounds.play("Whoosh", root.Position, 0.8)
end

---------------------------------------------------------------------------
-- Buffs and statuses
---------------------------------------------------------------------------

handlers.Buff = function(data)
	if data.kind and buffKinds[data.kind] then
		buffKinds[data.kind](data)
		return
	end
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
	elseif kind == "Guard" then
		-- Barq's counter guard: a thin lightning shell
		local shell = part({
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 6.5,
			Color = data.color,
			Material = Enum.Material.ForceField,
			Transparency = 0.1,
		})
		follow(model, duration, function(r)
			shell.CFrame = r.CFrame
		end, function()
			fade(shell, 0.2)
		end)
		highlight(model, data.color, duration, 0.7)
		Particles.burst(root.Position, "Sparks", data.color, 1)
		Sounds.play("Draw", root.Position, 1.2)
	elseif kind == "Shade" then
		-- Barq's shade: a dark see-through figure with a lightning edge
		local shadowColor = Color3.fromRGB(20, 24, 40)
		local parts = {}
		for _, child in model:GetDescendants() do
			if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" and child.Transparency < 1 then
				parts[child] = child.LocalTransparencyModifier
				child.LocalTransparencyModifier = 0.55
			end
		end
		local glow = Instance.new("Highlight")
		glow.Adornee = model
		glow.FillColor = shadowColor
		glow.FillTransparency = 0.25
		glow.OutlineColor = data.color
		glow.OutlineTransparency = 0.1
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		glow.Parent = folder
		Particles.attach(root, "Dark", shadowColor, duration, 30)
		Particles.burst(root.Position, "Sparks", data.color, 1.4)
		Sounds.play("Whoosh", root.Position, 0.7)
		local lastSpark = 0
		follow(model, duration, function(r, elapsed)
			-- The camera code resets transparency on the local hero: keep it faded
			for p in parts do
				if p.Parent then
					p.LocalTransparencyModifier = math.max(p.LocalTransparencyModifier, 0.55)
				end
			end
			if elapsed - lastSpark > 0.35 then
				lastSpark = elapsed
				Particles.burst(r.Position + Vector3.new(math.random() - 0.5, math.random() * 2 - 1, math.random() - 0.5) * 2, "Sparks", data.color, 0.4)
			end
		end, function()
			for p, old in parts do
				if p.Parent then
					p.LocalTransparencyModifier = old
				end
			end
			glow:Destroy()
			Particles.burst(rootOf(model) and rootOf(model).Position or root.Position, "Sparks", data.color, 1)
		end)
	elseif kind == "Speed" then
		-- A speed burst: a light streak behind the hero and faint ghost steps
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 1, 0)
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -1.6, 0)
		a1.Parent = root
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Color = ColorSequence.new(data.color)
		trail.LightEmission = 1
		trail.Lifetime = 0.25
		trail.Transparency = NumberSequence.new(0.45, 1)
		trail.Parent = root
		for _, item in { trail, a0, a1 } do
			Debris:AddItem(item, duration)
		end
		local steps = math.floor(duration / 0.3)
		for i = 1, steps do
			task.delay(i * 0.3, function()
				if model.Parent and root.AssemblyLinearVelocity.Magnitude > 8 then
					afterimage(model, data.color)
				end
			end)
		end
		Particles.burst(root.Position - Vector3.new(0, 2.5, 0), "Dust", nil, 0.5)
		Sounds.play("Whoosh", root.Position, 1.2)
	elseif kind == "Vanish" then
		-- Siraj's vanishing: gone for enemies, a faint ghost for his own team
		local owner = Players:GetPlayerFromCharacter(model)
		local myTeam = player.Team and player.Team.Name
		local ally = owner == player or (owner ~= nil and owner.Team ~= nil and owner.Team.Name == myTeam)
		local hidden = if ally then 0.65 else 1
		Particles.burst(root.Position, "Stars", data.color, 0.8)
		Particles.burst(root.Position - Vector3.new(0, 2, 0), "Dust", nil, 0.4)
		Sounds.play("Whoosh", root.Position, 1.4)
		local switched = {} -- lights and particles on his gear that would give him away
		if not ally then
			for _, child in model:GetDescendants() do
				if (child:IsA("Light") or child:IsA("ParticleEmitter") or child:IsA("Trail") or child:IsA("Beam")) and child.Enabled then
					switched[child] = true
					child.Enabled = false
				end
			end
		end
		local function fadeAll(value: number?)
			for _, child in model:GetDescendants() do
				if child:IsA("BasePart") or child:IsA("Decal") then
					if value then
						child.LocalTransparencyModifier = math.max(child.LocalTransparencyModifier, value)
					else
						child.LocalTransparencyModifier = 0
					end
				end
			end
		end
		local ended = false
		local function reveal()
			if ended then
				return
			end
			ended = true
			fadeAll(nil)
			for child in switched do
				if child.Parent then
					child.Enabled = true
				end
			end
			local r = rootOf(model)
			if r then
				Particles.burst(r.Position, "Stars", data.color, 0.6)
			end
		end
		follow(model, duration, function(_, elapsed)
			if ended then
				return
			end
			-- An attack ends it early (the server clears VanishUntil)
			if elapsed > 0.1 and (model:GetAttribute("VanishUntil") or 0) <= Workspace:GetServerTimeNow() then
				reveal()
				return
			end
			fadeAll(hidden)
		end, reveal)
	elseif kind == "Power" then
		-- Siraj after an ignition: a warm glow while the stolen light lasts
		highlight(model, data.color, duration, 0.88)
		Particles.attach(root, "Embers", data.color, duration, 14)
		Particles.burst(root.Position, "Stars", data.color, 1)
		Sounds.play("Magic", root.Position, 0.9)
	elseif kind == "ReaperStep" then
		-- Hassad's step: a dark venom trail and drifting wisps until the empowered strike lands
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0.8, 0)
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -2, 0)
		a1.Parent = root
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Color = ColorSequence.new(data.color, Color3.fromRGB(20, 30, 20))
		trail.LightEmission = 0.6
		trail.Lifetime = 0.4
		trail.Transparency = NumberSequence.new(0.35, 1)
		trail.Parent = root
		local glow = Instance.new("Highlight")
		glow.FillColor = Color3.fromRGB(15, 25, 15)
		glow.FillTransparency = 0.7
		glow.OutlineColor = data.color
		glow.OutlineTransparency = 0.25
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		glow.Parent = model
		Particles.burst(root.Position - Vector3.new(0, 2.5, 0), "Dark", Color3.fromRGB(20, 30, 20), 1)
		Sounds.play("Whoosh", root.Position, 0.8)
		local lastWisp, ended = 0, false
		follow(model, duration, function(r, elapsed)
			if ended then
				return
			end
			-- The server clears StepUntil when the empowered strike is used
			if elapsed > 0.2 and (model:GetAttribute("StepUntil") or 0) == 0 then
				ended = true
				trail.Enabled = false
				glow:Destroy()
				return
			end
			if elapsed - lastWisp > 0.3 then
				lastWisp = elapsed
				Particles.burst(r.Position - Vector3.new(0, 1.5, 0), "Dark", data.color, 0.35)
				if r.AssemblyLinearVelocity.Magnitude > 8 then
					afterimage(model, data.color)
				end
			end
		end, function()
			if glow.Parent then
				glow:Destroy()
			end
			for _, item in { trail, a0, a1 } do
				Debris:AddItem(item, 0.5)
			end
		end)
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
	if data.kind == "Poison" then
		-- Hassad's poison: a sick green tint and drops rising off the body
		local root = rootOf(model)
		highlight(model, Color3.fromRGB(110, 220, 80), duration, 0.75)
		if root then
			Particles.attach(root, "Heal", Color3.fromRGB(120, 230, 90), duration, 14)
		end
		return
	end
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
		local markRing = part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.12, 5, 5),
			Color = Color3.fromRGB(170, 60, 220),
			Transparency = 0.4,
		})
		follow(model, duration, function(r, elapsed)
			markRing.CFrame = CFrame.new(r.Position - Vector3.new(0, 2.85, 0)) * CFrame.Angles(0, elapsed * 2, 0) * CYLINDER_UP
		end, function()
			fade(markRing, 0.3)
		end)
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

-- Rotating circle of glowing marks on the ground
local function runeCircle(model: Instance, color: Color3, radius: number, duration: number)
	local pieces = {}
	local count = 16
	for i = 1, count do
		pieces[i] = part({ Size = Vector3.new(radius * 0.32, 0.08, 0.35), Color = color, Transparency = 0.1 })
	end
	local star = {
		part({ Size = Vector3.new(radius * 1.2, 0.06, radius * 1.2), Color = color, Transparency = 0.75 }),
		part({ Size = Vector3.new(radius * 1.2, 0.06, radius * 1.2), Color = WHITE, Transparency = 0.85 }),
	}
	follow(model, duration, function(root, elapsed)
		local ground = root.Position - Vector3.new(0, 2.85, 0)
		local grow = math.clamp(elapsed / 0.25, 0, 1)
		for i, piece in pieces do
			local angle = elapsed * 2 + i / count * math.pi * 2
			local r = radius * grow
			piece.CFrame = CFrame.new(ground + Vector3.new(math.cos(angle) * r, 0.1, math.sin(angle) * r))
				* CFrame.Angles(0, -angle, 0)
		end
		star[1].CFrame = CFrame.new(ground + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, -elapsed * 1.5, 0)
		star[2].CFrame = CFrame.new(ground + Vector3.new(0, 0.09, 0)) * CFrame.Angles(0, elapsed * 1.5 + math.rad(45), 0)
		star[1].Size = Vector3.new(radius * 1.2 * grow, 0.06, radius * 1.2 * grow)
		star[2].Size = star[1].Size
	end, function()
		for _, piece in pieces do
			fade(piece, 0.3)
		end
		for _, piece in star do
			fade(piece, 0.3)
		end
	end)
end

handlers.UltCast = function(data)
	local root = rootOf(data.model)
	if not root then
		return
	end
	runeCircle(data.model, data.color, 9, 1.4)
	-- Pillar of energy
	local pillar = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(60, 3, 3),
		CFrame = CFrame.new(root.Position + Vector3.new(0, 27, 0)) * CYLINDER_UP,
		Color = data.color,
		Transparency = 0.3,
	})
	fade(pillar, 0.7, { Size = Vector3.new(60, 9, 9) })
	ring(root.Position - Vector3.new(0, 2.8, 0), data.color, 14, 0.6)
	Particles.burst(root.Position, "Stars", data.color, 2.5)
	flash(root.Position, data.color, 40, 0.5)
	highlight(data.model, data.color, 0.8, 0.4)
	Sounds.play("Ultimate", root.Position)
	if data.model == player.Character and overlay then
		overlay.BackgroundColor3 = data.color
		overlay.BackgroundTransparency = 0.55
		TweenService:Create(overlay, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
		CameraShake.shake(0.6)
	end
end

---------------------------------------------------------------------------
-- Reveal (Theeb): red pulse for the revealing team + outlines through walls
---------------------------------------------------------------------------


handlers.Reveal = function(data)
	if data.team ~= myTeam() or not overlay then
		return
	end
	overlay.BackgroundColor3 = Color3.fromRGB(255, 40, 40)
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
	LegendaryEffects.register(handlers, areaStyles, buffKinds, {
		part = part,
		fade = fade,
		ring = ring,
		flash = flash,
		follow = follow,
		highlight = highlight,
		rootOf = rootOf,
		Particles = Particles,
		Sounds = Sounds,
		CameraShake = CameraShake,
	})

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
		if Config.DebugEffects then
			print("[KAFU] effect:", name)
		end
		local handler = handlers[name]
		if handler and data then
			local ok, err = pcall(handler, data)
			if not ok then
				warn("[KAFU] effect error", name, err)
			end
		end
	end)

	-- Server-side effect parts: Hassad's hook gets a chain, Najma's orb a light thread
	task.spawn(function()
		local serverEffects = Workspace:WaitForChild("KafuEffects", 30)
		if not serverEffects then
			return
		end
		serverEffects.ChildAdded:Connect(function(child)
			if not child:IsA("BasePart") then
				return
			end
			task.defer(function()
				local ownerName = child:GetAttribute("ChainOwner") or child:GetAttribute("Owner")
				local owner = ownerName and Players:FindFirstChild(ownerName)
				local character = owner and owner.Character
				local tool = character and character:FindFirstChildOfClass("Tool")
				local handle = (tool and tool:FindFirstChild("Handle")) or rootOf(character)
				if not handle or not child.Parent then
					return
				end
				local isChain = child:GetAttribute("ChainOwner") ~= nil
				local a0 = Instance.new("Attachment")
				a0.Parent = handle
				local a1 = Instance.new("Attachment")
				a1.Parent = child
				local beam = Instance.new("Beam")
				beam.Attachment0 = a0
				beam.Attachment1 = a1
				beam.FaceCamera = true
				beam.LightEmission = 1
				beam.Segments = 12
				if isChain then
					local color = child:GetAttribute("ChainColor") or WHITE
					beam.Color = ColorSequence.new(Color3.fromRGB(60, 50, 60), color)
					beam.Width0 = 0.3
					beam.Width1 = 0.3
					beam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
					beam.TextureMode = Enum.TextureMode.Static
					beam.TextureLength = 1
				else
					beam.Color = ColorSequence.new(child.Color)
					beam.Width0 = 0.08
					beam.Width1 = 0.2
					beam.Transparency = NumberSequence.new(0.5)
					beam.CurveSize0 = 2
				end
				beam.Parent = child
				child.Destroying:Connect(function()
					a0:Destroy()
				end)
			end)
		end)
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
