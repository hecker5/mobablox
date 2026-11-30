-- Builds each hero's weapon out of basic parts, as a Tool.
--
-- Convention (matches the default Tool grip): the Handle sits in the hand,
-- -Z points forward (where the arm points) and +Y points up out of the fist.
-- Replace these with real models from Studio later if you want.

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
	add(tool, h, { Size = Vector3.new(0.14, 0.12, 4.2), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 4.55, -2.1) * CFrame.Angles(math.rad(-28), 0, 0))
	addTrail(h, Vector3.new(0, 3.8, -3.9), Vector3.new(0, 5.2, -0.4))
	return tool
end

builders.Katana = function(accent)
	local tool, h = newTool("Katana", { Size = Vector3.new(0.28, 1.1, 0.28), Color = DARK, Material = Enum.Material.Fabric })
	add(tool, h, { Size = Vector3.new(0.9, 0.12, 0.6), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, 0.6, 0))
	add(tool, h, { Size = Vector3.new(0.1, 4.2, 0.32), Color = STEEL, Material = Enum.Material.Metal }, CFrame.new(0, 2.8, 0))
	add(tool, h, { Size = Vector3.new(0.06, 4.1, 0.06), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 2.8, -0.17))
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
	add(tool, h, { Size = Vector3.new(0.45, 0.45, 0.3), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 0, -6.7))
	addTrail(h, Vector3.new(0, 0, -8.4), Vector3.new(0, 0, -5.8))
	return tool
end

builders.GreatSword = function(accent)
	local tool, h = newTool("GreatSword", { Size = Vector3.new(0.4, 1.4, 0.4), Color = DARK, Material = Enum.Material.Fabric })
	add(tool, h, { Size = Vector3.new(2.2, 0.35, 0.7), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, 0.85, 0))
	add(tool, h, { Size = Vector3.new(0.5, 0.4, 0.5), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(0, -0.85, 0))
	-- Sword form
	local swordParts = {
		add(tool, h, { Size = Vector3.new(0.3, 7, 1.4), Color = STEEL, Material = Enum.Material.Metal }, CFrame.new(0, 4.5, 0)),
		add(tool, h, { Size = Vector3.new(0.34, 6.2, 0.3), Color = accent, Material = Enum.Material.Neon }, CFrame.new(0, 4.3, 0)),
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
		end
	end
end

function WeaponModels.build(weaponId: string, accent: Color3): Tool
	local builder = builders[weaponId]
	if not builder then
		builder = builders.Katana
	end
	local tool = builder(accent)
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
	return pieces
end

return WeaponModels
