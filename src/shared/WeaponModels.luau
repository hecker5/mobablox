-- Builds each hero's weapon out of basic parts, as a Tool.
--
-- Convention (matches the default Tool grip): the Handle sits in the hand,
-- -Z points forward (where the arm points) and +Y points up out of the fist.
-- A hero's real 3D weapon (ReplicatedStorage/KafuAssets/<HeroId>/Weapon) replaces these when present.

local KafuAssets = require(script.Parent.KafuAssets)

local WeaponModels = {}

local function makePart(props)
	local part = Instance.new("Part")
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		part[key] = value
	end
	return part
end

-- Adds a part to the tool, welded to the handle at the given offset.
local function add(tool, handle, props, offset: CFrame)
	local part = makePart(props)
	part.CFrame = handle.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0 = handle
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part
	part.Parent = tool
	return part
end

-- Cylinders in Roblox run along the X axis. These rotate them onto Y or Z.
local ALONG_Y = CFrame.Angles(0, 0, math.rad(90))
local ALONG_Z = CFrame.Angles(0, math.rad(90), 0)

local WOOD = Color3.fromRGB(105, 70, 40)
local DARK = Color3.fromRGB(35, 30, 30)
local STEEL = Color3.fromRGB(190, 195, 205)
local GOLD = Color3.fromRGB(215, 170, 70)

-- Two attachments that mark the edge of a blade; the client draws a trail between them when swinging.
local function addTrail(handle: BasePart, tip: Vector3, base: Vector3)
	local a = Instance.new("Attachment")
	a.Name = "TrailA"
	a.Position = tip
	a.Parent = handle
	local b = Instance.new("Attachment")
	b.Name = "TrailB"
	b.Position = base
	b.Parent = handle
end

-- A soft glow with a few drifting sparkles (magic edges and runes)
local function glow(part: BasePart, color: Color3, rate: number?)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 6
	light.Brightness = 1.2
	light.Parent = part
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkles.Color = ColorSequence.new(color)
	sparkles.LightEmission = 1
	sparkles.Size = NumberSequence.new(0.18, 0)
	sparkles.Lifetime = NumberRange.new(0.4, 0.8)
	sparkles.Rate = rate or 6
	sparkles.Speed = NumberRange.new(0.2, 0.8)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Parent = part
end

-- Parts that only show in one weapon form (Sarim's sword <-> shield)
local function setFormPart(part: BasePart, form: string, visible: boolean)
	part:SetAttribute("Form", form)
	part:SetAttribute("BaseTransparency", part.Transparency)
	if not visible then
		part.Transparency = 1
	end
end

local function newTool(name, handleProps)
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.ManualActivationOnly = true
	tool.Grip = CFrame.new()
	local handle = makePart(handleProps)
	handle.Name = "Handle"
	handle.CFrame = CFrame.new()
	handle.Parent = tool
	return tool, handle
end

local builders = {}

builders.Scythe = function(accent)
	local tool, h = newTool("Scythe", { Size = Vector3.new(0.35, 1.2, 0.35), Color = WOOD, Material = Enum.Material.Wood })
	add(tool, h, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(6.5, 0.3, 0.3), Color = DARK, Material = Enum.Material.Wood }, CFrame.new(0, 2, 0) * ALONG_Y)
	add(tool, h, { Size = Vector3.new(0.5, 0.5, 0.5), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 5.25, 0))
	-- Curved blade made of three angled segments
	add(tool, h, { Size = Vector3.new(0.12, 0.7, 1.8), Color = STEEL, Material = Enum.Material.Metal }, CFrame.new(0, 5.1, -1) * CFrame.Angles(math.rad(-10), 0, 0))
	add(tool, h, { Size = Vector3.new(0.12, 0.6, 1.6), Color = STEEL, Material = Enum.Material.Metal }, CFrame.new(0, 4.7, -2.5) * CFrame.Angles(math.rad(-30), 0, 0))
	add(tool, h, { Size = Vector3.new(0.12, 0.45, 1.2), Color = STEEL, Material = Enum.Material.Metal }, CFrame.new(0, 4, -3.5) * CFrame.Angles(math.rad(-55), 0, 0))
	local edge = add(tool, h, { Size = Vector3.new(0.14, 0.12, 4.2), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 4.55, -2.1) * CFrame.Angles(math.rad(-28), 0, 0))
	glow(edge, accent, 8)
	-- Back spike, collar and glowing runes on the shaft
	add(tool, h, { Size = Vector3.new(0.12, 0.35, 1.2), Color = STEEL, Material = Enum.Material.Metal }, CFrame.new(0, 5.2, 0.6) * CFrame.Angles(math.rad(30), 0, 0))
	add(tool, h, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 0.5, 0.5), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, 4.9, 0) * ALONG_Y)
	for i = 0, 2 do
		add(tool, h, { Size = Vector3.new(0.34, 0.2, 0.34), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 1.6 + i * 0.9, 0) * CFrame.Angles(0, math.rad(45), 0))
	end
	add(tool, h, { Size = Vector3.new(0.3, 0.6, 0.3), Color = STEEL, Material = Enum.Material.Metal }, CFrame.new(0, -1.1, 0) * CFrame.Angles(0, math.rad(45), 0))
	addTrail(h, Vector3.new(0, 3.8, -3.9), Vector3.new(0, 5.2, -0.4))
	return tool
end

builders.Katana = function(accent)
	local tool, h = newTool("Katana", { Size = Vector3.new(0.28, 1.1, 0.28), Color = DARK, Material = Enum.Material.Fabric })
	add(tool, h, { Size = Vector3.new(0.9, 0.12, 0.6), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, 0.6, 0))
	add(tool, h, { Size = Vector3.new(0.1, 4.2, 0.32), Color = STEEL, Material = Enum.Material.Metal }, CFrame.new(0, 2.8, 0))
	local edge = add(tool, h, { Size = Vector3.new(0.06, 4.1, 0.06), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 2.8, -0.17))
	glow(edge, accent, 6)
	for i = 0, 2 do
		add(tool, h, { Size = Vector3.new(0.11, 0.18, 0.12), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 1.2 + i * 0.35, 0.05))
	end
	add(tool, h, { Size = Vector3.new(0.12, 0.9, 0.12), Color = accent, Material = Enum.Material.Fabric }, CFrame.new(0.15, -1.05, 0) * CFrame.Angles(0, 0, math.rad(15)))
	add(tool, h, { Size = Vector3.new(0.3, 0.2, 0.3), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, -0.6, 0))
	addTrail(h, Vector3.new(0, 4.9, 0), Vector3.new(0, 1.1, 0))
	return tool
end

builders.Lantern = function(accent)
	local tool, h = newTool("Lantern", { Size = Vector3.new(0.3, 0.6, 0.3), Color = WOOD, Material = Enum.Material.Wood })
	add(tool, h, { Size = Vector3.new(0.12, 0.7, 0.12), Color = DARK, Material = Enum.Material.Metal }, CFrame.new(0, -0.6, 0))
	add(tool, h, { Size = Vector3.new(1.1, 0.2, 1.1), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, -1, 0))
	local glass = add(tool, h, { Size = Vector3.new(0.85, 1.1, 0.85), Color = accent, Material = Enum.Material.Neon, Transparency = 0.15 }, CFrame.new(0, -1.65, 0))
	add(tool, h, { Size = Vector3.new(1.1, 0.2, 1.1), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, -2.3, 0))
	for _, x in { -0.47, 0.47 } do
		for _, z in { -0.47, 0.47 } do
			add(tool, h, { Size = Vector3.new(0.1, 1.2, 0.1), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(x, -1.65, z))
		end
	end
	local light = Instance.new("PointLight")
	light.Color = accent
	light.Range = 14
	light.Brightness = 2
	light.Parent = glass
	return tool
end

builders.Orb = function(accent)
	-- The big orb itself floats separately (created by AbilityService). The hand holds a small crystal.
	local tool, h = newTool("Orb", { Size = Vector3.new(0.4, 0.4, 0.4), Color = GOLD, Material = Enum.Material.Metal })
	add(tool, h, { Size = Vector3.new(0.35, 0.9, 0.35), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 0.6, 0) * CFrame.Angles(0, math.rad(45), 0))
	return tool
end

builders.SpearShield = function(accent)
	local tool, h = newTool("Spear", { Size = Vector3.new(0.35, 0.35, 1), Color = DARK, Material = Enum.Material.Fabric })
	add(tool, h, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(9, 0.28, 0.28), Color = WOOD, Material = Enum.Material.Wood }, CFrame.new(0, 0, -2.5) * ALONG_Z)
	add(tool, h, { Size = Vector3.new(0.5, 0.12, 1.6), Color = STEEL, Material = Enum.Material.Metal }, CFrame.new(0, 0, -7.6))
	add(tool, h, { Size = Vector3.new(0.12, 0.5, 1.6), Color = STEEL, Material = Enum.Material.Metal }, CFrame.new(0, 0, -7.6))
	local core = add(tool, h, { Size = Vector3.new(0.45, 0.45, 0.3), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 0, -6.7))
	glow(core, accent, 5)
	add(tool, h, { Size = Vector3.new(0.08, 0.9, 0.35), Color = Color3.fromRGB(190, 40, 40), Material = Enum.Material.Fabric }, CFrame.new(0.12, -0.45, -6.3) * CFrame.Angles(0, 0, math.rad(12)))
	add(tool, h, { Size = Vector3.new(0.08, 0.75, 0.3), Color = Color3.fromRGB(240, 236, 228), Material = Enum.Material.Fabric }, CFrame.new(-0.12, -0.4, -6.2) * CFrame.Angles(0, 0, math.rad(-10)))
	add(tool, h, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 0.4, 0.4), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, 0, -6.4) * ALONG_Z)
	addTrail(h, Vector3.new(0, 0, -8.4), Vector3.new(0, 0, -5.8))
	return tool
end

local function glowing(part: BasePart, color: Color3): BasePart
	glow(part, color, 6)
	return part
end

builders.GreatSword = function(accent)
	local tool, h = newTool("GreatSword", { Size = Vector3.new(0.4, 1.4, 0.4), Color = DARK, Material = Enum.Material.Fabric })
	add(tool, h, { Size = Vector3.new(2.2, 0.35, 0.7), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, 0.85, 0))
	add(tool, h, { Size = Vector3.new(0.5, 0.4, 0.5), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, -0.85, 0))
	-- Sword form
	local swordParts = {
		add(tool, h, { Size = Vector3.new(0.3, 7, 1.4), Color = STEEL, Material = Enum.Material.Metal }, CFrame.new(0, 4.5, 0)),
		glowing(add(tool, h, { Size = Vector3.new(0.34, 6.2, 0.3), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 4.3, 0)), accent),
		add(tool, h, { Size = Vector3.new(0.3, 0.8, 0.9), Color = STEEL, Material = Enum.Material.Metal }, CFrame.new(0, 8.3, 0) * CFrame.Angles(math.rad(45), 0, 0)),
	}
	for _, part in swordParts do
		setFormPart(part, "Sword", true)
	end
	-- Shield form: the blade folds into a big tower shield in front of the hand
	local shieldParts = {
		add(tool, h, { Size = Vector3.new(5, 7, 0.5), Color = STEEL, Material = Enum.Material.Metal }, CFrame.new(0, 1.2, -1.2)),
		add(tool, h, { Size = Vector3.new(5.4, 0.4, 0.6), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, 4.7, -1.2)),
		add(tool, h, { Size = Vector3.new(5.4, 0.4, 0.6), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, -2.3, -1.2)),
		add(tool, h, { Size = Vector3.new(0.4, 7.4, 0.6), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(2.6, 1.2, -1.2)),
		add(tool, h, { Size = Vector3.new(0.4, 7.4, 0.6), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(-2.6, 1.2, -1.2)),
		add(tool, h, { Size = Vector3.new(1.6, 1.6, 0.7), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 1.6, -1.3) * CFrame.Angles(0, 0, math.rad(45))),
	}
	for _, part in shieldParts do
		setFormPart(part, "Shield", false)
	end
	addTrail(h, Vector3.new(0, 8.4, 0), Vector3.new(0, 1.3, 0))
	return tool
end

builders.WarHammer = function(accent)
	local tool, h = newTool("WarHammer", { Size = Vector3.new(0.45, 1.4, 0.45), Color = WOOD, Material = Enum.Material.Wood })
	add(tool, h, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(5.6, 0.4, 0.4), Color = DARK, Material = Enum.Material.Wood }, CFrame.new(0, 3.2, 0) * ALONG_Y)
	add(tool, h, { Size = Vector3.new(0.6, 0.5, 0.6), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, -0.9, 0))
	-- Hammer head with golden caps and a lion emblem on each side
	add(tool, h, { Size = Vector3.new(1.9, 1.9, 3.4), Color = Color3.fromRGB(70, 62, 55), Material = Enum.Material.Metal }, CFrame.new(0, 6.2, 0))
	for _, z in { -1.85, 1.85 } do
		add(tool, h, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 2.3, 2.3), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, 6.2, z) * ALONG_Z)
	end
	for _, x in { -0.98, 0.98 } do
		local emblem = add(tool, h, { Size = Vector3.new(0.08, 1, 1), Color = accent, Material = Enum.Material.Neon }, CFrame.new(x, 6.2, 0) * CFrame.Angles(math.rad(45), 0, 0))
		glow(emblem, accent, 5)
	end
	add(tool, h, { Size = Vector3.new(2, 0.25, 3.5), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, 7.2, 0))
	for i = 0, 2 do
		add(tool, h, { Size = Vector3.new(0.48, 0.18, 0.48), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 1.8 + i * 1, 0))
	end
	addTrail(h, Vector3.new(0, 7.1, -1.9), Vector3.new(0, 5.3, -1.9))
	return tool
end

builders.StoneFists = function(accent)
	-- The right fist is the "tool"; the left fist is added as an off-hand piece
	local tool, h = newTool("StoneFists", { Size = Vector3.new(1.5, 1.5, 1.7), Color = Color3.fromRGB(110, 95, 85), Material = Enum.Material.Slate })
	for i = -1, 1 do
		add(tool, h, { Size = Vector3.new(0.35, 0.45, 0.4), Color = Color3.fromRGB(90, 78, 70), Material = Enum.Material.Slate }, CFrame.new(i * 0.45, 0.35, -0.95))
	end
	local crack = add(tool, h, { Size = Vector3.new(1.52, 0.1, 0.9), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(12)))
	add(tool, h, { Size = Vector3.new(0.1, 1.2, 1.72), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0.3, 0, 0))
	glow(crack, accent, 6)
	addTrail(h, Vector3.new(0, 0.5, -0.9), Vector3.new(0, -0.5, -0.9))
	return tool
end

builders.WaterStaff = function(accent)
	local tool, h = newTool("WaterStaff", { Size = Vector3.new(0.35, 1.2, 0.35), Color = WOOD, Material = Enum.Material.Wood })
	add(tool, h, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(6.4, 0.3, 0.3), Color = Color3.fromRGB(230, 225, 210), Material = Enum.Material.Wood }, CFrame.new(0, 2.4, 0) * ALONG_Y)
	-- Golden cradle holding a floating water crystal
	for i = 0, 2 do
		local angle = i * math.pi * 2 / 3
		add(tool, h, { Size = Vector3.new(0.14, 1.2, 0.14), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(math.cos(angle) * 0.45, 5.9, math.sin(angle) * 0.45) * CFrame.Angles(math.sin(angle) * 0.4, 0, -math.cos(angle) * 0.4))
	end
	local crystal = add(tool, h, { Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 1.1, 1.1), Color = accent, Material = Enum.Material.Glass, Transparency = 0.2 }, CFrame.new(0, 6.6, 0))
	add(tool, h, { Shape = Enum.PartType.Ball, Size = Vector3.new(0.6, 0.6, 0.6), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 6.6, 0))
	glow(crystal, accent, 12)
	for i = 0, 3 do
		local angle = i * math.pi / 2
		add(tool, h, { Shape = Enum.PartType.Ball, Size = Vector3.new(0.22, 0.22, 0.22), Color = accent, Material = Enum.Material.Neon }, CFrame.new(math.cos(angle) * 0.9, 6.3 + (i % 2) * 0.5, math.sin(angle) * 0.9))
	end
	add(tool, h, { Size = Vector3.new(0.5, 0.25, 0.5), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, 5.4, 0))
	return tool
end

builders.Bow = function(accent)
	local tool, h = newTool("Bow", { Size = Vector3.new(0.3, 1, 0.35), Color = Color3.fromRGB(90, 60, 35), Material = Enum.Material.Wood })
	-- Recurved limbs above and below the grip, curving back toward the archer
	local tips = {}
	for _, sign in { 1, -1 } do
		local previous = Vector3.new(0, sign * 0.5, 0)
		for i = 1, 5 do
			local y = sign * (0.5 + i * 0.6)
			local z = 0.04 * i * i - (if i == 5 then -0.15 else 0)
			local point = Vector3.new(0, y, z)
			local mid = (previous + point) / 2
			local length = (point - previous).Magnitude
			-- Segment runs along its Y axis; tilt it around X toward the next point
			local delta = point - previous
			local tilt = math.atan2(delta.Z, delta.Y)
			add(tool, h, { Size = Vector3.new(0.18, length + 0.05, 0.22), Color = if i % 2 == 0 then GOLD else Color3.fromRGB(110, 75, 45), Material = Enum.Material.Wood }, CFrame.new(mid) * CFrame.Angles(tilt, 0, 0))
			previous = point
		end
		tips[sign] = previous
	end
	local gem = add(tool, h, { Size = Vector3.new(0.36, 0.36, 0.36), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 0, -0.2) * CFrame.Angles(0, math.rad(45), math.rad(45)))
	glow(gem, accent, 6)
	-- Glowing string
	local top = Instance.new("Attachment")
	top.Position = tips[1]
	top.Parent = h
	local bottom = Instance.new("Attachment")
	bottom.Position = tips[-1]
	bottom.Parent = h
	local string_ = Instance.new("Beam")
	string_.Attachment0 = top
	string_.Attachment1 = bottom
	string_.Width0 = 0.06
	string_.Width1 = 0.06
	string_.Color = ColorSequence.new(accent)
	string_.LightEmission = 1
	string_.FaceCamera = true
	string_.Parent = h
	return tool
end

builders.MachineGun = function(accent)
	local tool, h = newTool("MachineGun", { Size = Vector3.new(0.4, 1, 0.5), Color = DARK, Material = Enum.Material.Metal })
	add(tool, h, { Size = Vector3.new(0.8, 0.9, 3), Color = Color3.fromRGB(70, 70, 75), Material = Enum.Material.Metal }, CFrame.new(0, 0.6, -0.8))
	add(tool, h, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.6, 0.35, 0.35), Color = DARK, Material = Enum.Material.Metal }, CFrame.new(0, 0.7, -3.5) * ALONG_Z)
	add(tool, h, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 1.1, 1.1), Color = accent, Material = Enum.Material.Metal }, CFrame.new(0, 0, -1.1))
	add(tool, h, { Size = Vector3.new(0.82, 0.15, 2.4), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 1.1, -0.8))
	add(tool, h, { Size = Vector3.new(0.5, 0.7, 1.4), Color = WOOD, Material = Enum.Material.Wood }, CFrame.new(0, 0.5, 1.2))
	return tool
end

builders.Sniper = function(accent)
	local tool, h = newTool("Sniper", { Size = Vector3.new(0.35, 0.9, 0.45), Color = WOOD, Material = Enum.Material.Wood })
	add(tool, h, { Size = Vector3.new(0.4, 0.8, 1.8), Color = WOOD, Material = Enum.Material.Wood }, CFrame.new(0, 0.45, 1.3))
	add(tool, h, { Size = Vector3.new(0.45, 0.55, 3), Color = DARK, Material = Enum.Material.Metal }, CFrame.new(0, 0.65, -1))
	add(tool, h, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(4.2, 0.2, 0.2), Color = DARK, Material = Enum.Material.Metal }, CFrame.new(0, 0.7, -4.6) * ALONG_Z)
	add(tool, h, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 0.38, 0.38), Color = Color3.fromRGB(50, 50, 55), Material = Enum.Material.Metal }, CFrame.new(0, 1.2, -1) * ALONG_Z)
	add(tool, h, { Size = Vector3.new(0.3, 0.3, 0.05), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 1.2, -1.82))
	return tool
end

-- Shows the parts of one form and hides the other (Sarim: "Sword" / "Shield").
function WeaponModels.setForm(tool: Instance?, form: string)
	if not tool then
		return
	end
	for _, part in tool:GetDescendants() do
		if part:IsA("BasePart") and part:GetAttribute("Form") then
			local visible = part:GetAttribute("Form") == form
			part.Transparency = if visible then (part:GetAttribute("BaseTransparency") or 0) else 1
			for _, effect in part:GetChildren() do
				if effect:IsA("ParticleEmitter") or effect:IsA("Light") then
					effect.Enabled = visible
				end
			end
		end
	end
end

-- Builds the tool from a hero's 3D weapon model (KafuAssets/<HeroId>/Weapon).
-- The model's "Grip" attachment is placed on the Handle, so the hand holds it there.
local function buildFromModel(weaponId: string, source: Instance, accent: Color3): Tool?
	local model = source:Clone()
	local grip = model:FindFirstChild("Grip", true)
	if not (grip and grip:IsA("Attachment")) then
		warn("[KAFU] weapon model for", weaponId, "has no Grip attachment; using the built-from-parts weapon")
		model:Destroy()
		return nil
	end
	local gripCFrame = grip.WorldCFrame

	local tool, handle = newTool(weaponId, { Size = Vector3.new(0.4, 0.4, 0.4), Transparency = 1 })
	local parts = {}
	if model:IsA("BasePart") then
		table.insert(parts, model)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	if #parts == 0 then
		model:Destroy()
		tool:Destroy()
		return nil
	end

	-- Marker attachments (TrailA/TrailB for swing trails, BeamA/BeamB for a bow string ...),
	-- moved onto the Handle with their names
	for _, mark in model:GetDescendants() do
		if mark:IsA("Attachment") and mark ~= grip and not handle:FindFirstChild(mark.Name) then
			local a = Instance.new("Attachment")
			a.Name = mark.Name
			a.CFrame = gripCFrame:ToObjectSpace(mark.WorldCFrame)
			a.Parent = handle
		end
	end
	local beamA, beamB = handle:FindFirstChild("BeamA"), handle:FindFirstChild("BeamB")
	if beamA and beamB then
		local beam = Instance.new("Beam")
		beam.Name = "String"
		beam.Attachment0 = beamA
		beam.Attachment1 = beamB
		beam.Width0 = 0.06
		beam.Width1 = 0.06
		beam.Color = ColorSequence.new(accent)
		beam.LightEmission = 1
		beam.FaceCamera = true
		beam.Parent = handle
	end
	local defaultForm = model:GetAttribute("DefaultForm")

	for _, part in parts do
		local offset = gripCFrame:ToObjectSpace(part.CFrame)
		for _, joint in part:GetChildren() do
			if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
				joint:Destroy()
			end
		end
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CFrame = handle.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0 = handle
		weld.Part1 = part
		weld.C0 = offset
		weld.Parent = part
		part.Parent = tool
		-- Glowing parts (set up in Studio as Neon) get a light and sparkles
		if part:GetAttribute("Glow") then
			glow(part, part.Color, 5)
		end
		-- Parts of one weapon form (Sarim's sword / shield): only the default form shows
		local form = part:GetAttribute("Form")
		if form then
			setFormPart(part, form, defaultForm == nil or form == defaultForm)
		end
	end
	model:Destroy()
	return tool
end

-- heroId is optional: when that hero has a 3D weapon model, it is used instead of the parts.
function WeaponModels.build(weaponId: string, accent: Color3, heroId: string?): Tool
	local tool
	local source = KafuAssets.get(heroId, "Weapon")
	if source then
		tool = buildFromModel(weaponId, source, accent)
	end
	if not tool then
		local builder = builders[weaponId] or builders.Katana
		tool = builder(accent)
	end
	tool:SetAttribute("Weapon", weaponId)
	return tool
end

-- Off-hand pieces (welded to a body part rather than held in the tool).
-- Returns a list of { part = BasePart, limb = string, offset = CFrame }
function WeaponModels.buildOffhand(weaponId: string, accent: Color3)
	local pieces = {}
	if weaponId == "SpearShield" then
		local shield = makePart({
			Name = "RoundShield",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.4, 3.6, 3.6),
			Color = Color3.fromRGB(150, 100, 55),
			Material = Enum.Material.Wood,
		})
		local boss = makePart({
			Name = "ShieldBoss",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.5, 1.2, 1.2),
			Color = accent,
			Material = Enum.Material.Neon,
		})
		local rim = makePart({
			Name = "ShieldRim",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.3, 3.9, 3.9),
			Color = GOLD,
			Material = Enum.Material.Metal,
		})
		table.insert(pieces, { part = rim, limb = "LeftLowerArm", offset = CFrame.new(-0.45, 0, 0) })
		table.insert(pieces, { part = shield, limb = "LeftLowerArm", offset = CFrame.new(-0.55, 0, 0) })
		table.insert(pieces, { part = boss, limb = "LeftLowerArm", offset = CFrame.new(-0.75, 0, 0) })
	end
	if weaponId == "StoneFists" then
		local fist = makePart({
			Name = "LeftStoneFist",
			Size = Vector3.new(1.5, 1.5, 1.7),
			Color = Color3.fromRGB(110, 95, 85),
			Material = Enum.Material.Slate,
		})
		local crack = makePart({
			Name = "LeftFistCrack",
			Size = Vector3.new(0.1, 1.2, 1.72),
			Color = accent,
			Material = Enum.Material.Neon,
		})
		table.insert(pieces, { part = fist, limb = "LeftHand", offset = CFrame.new(0, -0.3, 0) })
		table.insert(pieces, { part = crack, limb = "LeftHand", offset = CFrame.new(-0.3, -0.3, 0) })
	end
	return pieces
end

return WeaponModels
