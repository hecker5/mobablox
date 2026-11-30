-- Builds the map "الدرعية" from MapLayout, sets up sunset lighting, and returns
-- the info MatchService needs (point, spawn rooms, doors, health packs).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local MapLayout = require(script.Parent.MapLayout)

local MapBuilder = {}

local C = MapLayout.Colors
local CYLINDER_UP = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis X -> Y

local function makePart(parent: Instance, cframe: CFrame, size: Vector3, material, color: Color3, props)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CFrame = cframe
	part.Size = size
	part.Material = material or Enum.Material.Sandstone
	part.Color = color or C.Mud
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for key, value in props do
			part[key] = value
		end
	end
	part.Parent = parent
	return part
end

local function decor(parent, cframe, size, material, color, props)
	local part = makePart(parent, cframe, size, material, color, props)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function materialOf(name: string?)
	if name and Enum.Material[name] then
		return Enum.Material[name]
	end
	return Enum.Material.Sandstone
end

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------

local function buildCrenellations(parent, center: Vector3, length: number, alongX: boolean, color)
	-- Najdi stepped "شرافات" on top of roof edges
	local count = math.floor(length / 3)
	for i = 0, count - 1 do
		local offset = -length / 2 + 1.5 + i * 3
		local pos = if alongX then center + Vector3.new(offset, 0, 0) else center + Vector3.new(0, 0, offset)
		makePart(parent, CFrame.new(pos) * CFrame.Angles(0, if alongX then 0 else math.rad(90), 0), Vector3.new(1.2, 1.4, 0.8), Enum.Material.Sandstone, color)
	end
end

local FACES = {
	["+x"] = { normal = Vector3.xAxis, along = Vector3.zAxis },
	["-x"] = { normal = -Vector3.xAxis, along = Vector3.zAxis },
	["+z"] = { normal = Vector3.zAxis, along = Vector3.xAxis },
	["-z"] = { normal = -Vector3.zAxis, along = Vector3.xAxis },
}

local function faceInfo(size: Vector3, face: string)
	local info = FACES[face]
	local depth = if info.normal.X ~= 0 then size.X else size.Z
	local width = if info.along.X ~= 0 then size.X else size.Z
	return info, depth / 2, width
end

local function buildHouse(parent, spec)
	local model = Instance.new("Model")
	model.Name = "House"
	local size = spec.size
	local base = spec.pos
	local color = spec.color or C.Mud
	local h = size.Y

	makePart(model, CFrame.new(base + Vector3.new(0, h / 2, 0)), size, Enum.Material.Sandstone, color)
	-- Darker plinth
	makePart(model, CFrame.new(base + Vector3.new(0, 0.75, 0)), size + Vector3.new(0.4, 1.5 - h, 0.4), Enum.Material.Sandstone, C.MudDark)
	-- Light band near the top
	decor(model, CFrame.new(base + Vector3.new(0, h - 1.6, 0)), size + Vector3.new(0.3, 0.6 - h, 0.3), Enum.Material.Sandstone, C.MudLight)

	-- Roof parapets
	local parapet = spec.parapet
	if parapet then
		local roofY = h + 0.75
		local edges = {}
		if parapet == "all" or parapet == "ns" then
			table.insert(edges, { pos = base + Vector3.new(0, roofY, size.Z / 2 - 0.4), length = size.X, alongX = true })
			table.insert(edges, { pos = base + Vector3.new(0, roofY, -size.Z / 2 + 0.4), length = size.X, alongX = true })
		end
		if parapet == "all" then
			table.insert(edges, { pos = base + Vector3.new(size.X / 2 - 0.4, roofY, 0), length = size.Z, alongX = false })
			table.insert(edges, { pos = base + Vector3.new(-size.X / 2 + 0.4, roofY, 0), length = size.Z, alongX = false })
		end
		for _, edge in edges do
			local wallSize = if edge.alongX then Vector3.new(edge.length, 1.5, 0.8) else Vector3.new(0.8, 1.5, edge.length)
			makePart(model, CFrame.new(edge.pos), wallSize, Enum.Material.Sandstone, color)
			buildCrenellations(model, edge.pos + Vector3.new(0, 1.45, 0), edge.length, edge.alongX, color)
		end
	end

	-- Door, windows and wooden water spouts (مرازيم) on every face
	for faceName in FACES do
		local info, halfDepth, width = faceInfo(size, faceName)
		local faceCenter = base + info.normal * (halfDepth + 0.1)
		local rotation = CFrame.lookAt(Vector3.zero, info.normal)
		if faceName == spec.door then
			decor(model, CFrame.new(faceCenter + Vector3.new(0, 3.5, 0)) * rotation, Vector3.new(4, 7, 0.4), Enum.Material.WoodPlanks, C.DoorWood)
			decor(model, CFrame.new(faceCenter + Vector3.new(0, 7.4, 0)) * rotation, Vector3.new(5, 0.8, 0.6), Enum.Material.Wood, C.Wood)
		end
		-- Small windows high on the wall
		local windowCount = math.max(1, math.floor(width / 7))
		for i = 1, windowCount do
			local offset = -width / 2 + i * width / (windowCount + 1)
			if not (faceName == spec.door and math.abs(offset) < 3.5) then
				local pos = faceCenter + info.along * offset + Vector3.new(0, h * 0.62, 0)
				decor(model, CFrame.new(pos) * rotation, Vector3.new(1.3, 1.3, 0.3), Enum.Material.Wood, Color3.fromRGB(45, 32, 24))
				-- Little triangle vent above (two rotated squares)
				decor(model, CFrame.new(pos + Vector3.new(0, 1.6, 0)) * rotation * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(0.6, 0.6, 0.3), Enum.Material.Sandstone, C.MudDark)
			end
		end
		-- Wooden spouts at roof level
		local spoutCount = math.max(1, math.floor(width / 9))
		for i = 1, spoutCount do
			local offset = -width / 2 + i * width / (spoutCount + 1)
			local pos = faceCenter + info.along * offset + info.normal * 0.7 + Vector3.new(0, h - 0.6, 0)
			decor(model, CFrame.new(pos) * rotation, Vector3.new(0.4, 0.4, 1.6), Enum.Material.Wood, C.Wood)
		end
	end

	model.Parent = parent
	return model
end

local function buildTower(parent, spec)
	local model = Instance.new("Model")
	model.Name = "Tower"
	local w, h = spec.width, spec.height
	local tiers = { { w = w, h = h * 0.5 }, { w = w * 0.85, h = h * 0.3 }, { w = w * 0.7, h = h * 0.2 } }
	local y = 0
	for index, tier in tiers do
		local color = if index % 2 == 0 then C.MudLight else C.Mud
		makePart(model, CFrame.new(spec.pos + Vector3.new(0, y + tier.h / 2, 0)), Vector3.new(tier.w, tier.h, tier.w), Enum.Material.Sandstone, color)
		-- Triangle windows on each side
		for _, normal in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
			local pos = spec.pos + normal * (tier.w / 2 + 0.05) + Vector3.new(0, y + tier.h * 0.6, 0)
			decor(model, CFrame.new(pos) * CFrame.lookAt(Vector3.zero, normal) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(0.9, 0.9, 0.2), Enum.Material.Wood, Color3.fromRGB(45, 32, 24))
		end
		y += tier.h
	end
	local top = tiers[#tiers].w
	for _, side in { { Vector3.new(0, 0, top / 2 - 0.4), true }, { Vector3.new(0, 0, -top / 2 + 0.4), true }, { Vector3.new(top / 2 - 0.4, 0, 0), false }, { Vector3.new(-top / 2 + 0.4, 0, 0), false } } do
		buildCrenellations(model, spec.pos + side[1] + Vector3.new(0, y + 0.7, 0), top, side[2], C.Mud)
	end
	model.Parent = parent
	return model
end

local function buildPalm(parent, spec)
	local model = Instance.new("Model")
	model.Name = "Palm"
	local height = spec.height or 20
	local segments = 6
	local segmentHeight = height / segments
	local lean = Vector3.new(math.sin(spec.pos.X * 0.37) * 0.6, 0, math.cos(spec.pos.Z * 0.41) * 0.6)
	local pos = spec.pos
	for i = 1, segments do
		local nextPos = pos + Vector3.new(0, segmentHeight, 0) + lean * (i / segments)
		local mid = (pos + nextPos) / 2
		local diameter = 1.4 - i * 0.08
		local cf = CFrame.lookAt(mid, nextPos) * CFrame.Angles(0, math.rad(90), 0)
		local trunk = makePart(model, cf, Vector3.new(segmentHeight + 0.3, diameter, diameter), Enum.Material.Wood, Color3.fromRGB(120 - i * 3, 88 - i * 2, 58), {
			Shape = Enum.PartType.Cylinder,
		})
		trunk.CastShadow = true
		pos = nextPos
	end
	local top = pos
	-- Fronds
	for i = 1, 9 do
		local yaw = math.rad(i * 40)
		local droop = math.rad(28 + (i % 3) * 8)
		local cf = CFrame.new(top) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-droop, 0, 0) * CFrame.new(0, 0, -3.6)
		decor(model, cf, Vector3.new(1.6, 0.15, 7.5), Enum.Material.LeafyGrass, Color3.fromRGB(70 + (i % 3) * 10, 120 + (i % 2) * 15, 48))
	end
	-- Dates
	for i = 1, 4 do
		local angle = i * math.pi / 2
		decor(model, CFrame.new(top + Vector3.new(math.cos(angle) * 0.7, -0.8, math.sin(angle) * 0.7)), Vector3.new(0.8, 0.8, 0.8), Enum.Material.SmoothPlastic, Color3.fromRGB(150, 70, 30), {
			Shape = Enum.PartType.Ball,
		})
	end
	model.Parent = parent
	return model
end

local function buildRamp(parent, spec)
	local mid = (spec.from + spec.to) / 2
	local length = (spec.to - spec.from).Magnitude
	-- Top surface of the slab lies on the line between `from` and `to`
	local cf = CFrame.lookAt(mid, spec.to) * CFrame.new(0, -0.5, 0)
	makePart(parent, cf, Vector3.new(spec.width, 1, length + 1), Enum.Material.Sandstone, C.MudDark)
end

local function buildCrate(parent, spec)
	local size = spec.size
	local base = spec.pos
	makePart(parent, CFrame.new(base + Vector3.new(0, size.Y / 2, 0)), size, Enum.Material.WoodPlanks, C.Wood)
	decor(parent, CFrame.new(base + Vector3.new(0, size.Y / 2, 0)), size + Vector3.new(0.2, -size.Y + 0.4, 0.2), Enum.Material.Wood, C.DoorWood)
end

local function buildAwning(parent, spec)
	local size = spec.size
	local base = spec.pos
	for _, x in { -size.X / 2 + 0.3, size.X / 2 - 0.3 } do
		for _, z in { -size.Z / 2 + 0.3, size.Z / 2 - 0.3 } do
			makePart(parent, CFrame.new(base + Vector3.new(x, size.Y / 2, z)), Vector3.new(0.4, size.Y, 0.4), Enum.Material.Wood, C.Wood)
		end
	end
	-- Slanted cloth roof
	decor(parent, CFrame.new(base + Vector3.new(0, size.Y + 0.2, 0)) * CFrame.Angles(math.rad(10), 0, 0), Vector3.new(size.X + 1, 0.2, size.Z + 1), Enum.Material.Fabric, spec.color)
	-- Counter (cover)
	makePart(parent, CFrame.new(base + Vector3.new(0, 1.6, 0)), Vector3.new(size.X - 1, 3.2, 1.2), Enum.Material.WoodPlanks, C.Wood)
	-- Goods on the counter
	for i = -1, 1 do
		decor(parent, CFrame.new(base + Vector3.new(i * 2.2, 3.6, 0)), Vector3.new(1.2, 0.8, 1), Enum.Material.Fabric, Color3.fromHSV((i + 2) * 0.12, 0.6, 0.85))
	end
end

local function buildLamp(parent, spec)
	local post = makePart(parent, CFrame.new(spec.pos - Vector3.new(0, spec.pos.Y / 2, 0)), Vector3.new(0.5, spec.pos.Y, 0.5), Enum.Material.Wood, C.Wood)
	post.CanQuery = false
	local lamp = decor(parent, CFrame.new(spec.pos + Vector3.new(0, 0.6, 0)), Vector3.new(1, 1.2, 1), Enum.Material.Neon, Color3.fromRGB(255, 190, 110))
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 180, 100)
	light.Range = 22
	light.Brightness = 1.6
	light.Shadows = true
	light.Parent = lamp
end

local function buildWell(parent, spec)
	local base = spec.pos
	makePart(parent, CFrame.new(base + Vector3.new(0, 1.5, 0)) * CYLINDER_UP, Vector3.new(3, 7, 7), Enum.Material.Sandstone, C.Stone, {
		Shape = Enum.PartType.Cylinder,
	})
	decor(parent, CFrame.new(base + Vector3.new(0, 3.05, 0)) * CYLINDER_UP, Vector3.new(0.1, 5, 5), Enum.Material.Glass, C.Water, {
		Shape = Enum.PartType.Cylinder,
		Transparency = 0.2,
	})
	for _, x in { -3, 3 } do
		makePart(parent, CFrame.new(base + Vector3.new(x, 4, 0)), Vector3.new(0.5, 5, 0.5), Enum.Material.Wood, C.Wood)
	end
	makePart(parent, CFrame.new(base + Vector3.new(0, 6.6, 0)), Vector3.new(7, 0.5, 0.5), Enum.Material.Wood, C.Wood)
end

local function buildSpec(parent, spec)
	local kind = spec.kind
	if kind == "block" or kind == "wall" or kind == "plank" then
		local material = if kind == "plank" then Enum.Material.WoodPlanks else materialOf(spec.material)
		local color = spec.color or (if kind == "plank" then C.Wood else C.MudDark)
		local cf = CFrame.new(spec.pos) * CFrame.Angles(0, math.rad(spec.rot or 0), 0)
		makePart(parent, cf, spec.size, material, color)
	elseif kind == "house" then
		buildHouse(parent, spec)
	elseif kind == "tower" then
		buildTower(parent, spec)
	elseif kind == "palm" then
		buildPalm(parent, spec)
	elseif kind == "ramp" then
		buildRamp(parent, spec)
	elseif kind == "crate" then
		buildCrate(parent, spec)
	elseif kind == "awning" then
		buildAwning(parent, spec)
	elseif kind == "lamp" then
		buildLamp(parent, spec)
	elseif kind == "well" then
		buildWell(parent, spec)
	elseif kind == "rock" then
		local cf = CFrame.new(spec.pos + Vector3.new(0, spec.size.Y / 2 - 0.5, 0)) * CFrame.Angles(0, math.rad(spec.rot or 0), math.rad((spec.rot or 0) * 0.2))
		local rock = makePart(parent, cf, spec.size, Enum.Material.Slate, C.Rock)
		if spec.noCollide then
			rock.CanCollide = false
			rock.CanQuery = false
		end
	elseif kind == "water" then
		decor(parent, CFrame.new(spec.pos), spec.size, Enum.Material.Glass, C.Water, { Transparency = 0.25 })
	end
end

-- Mirror a spec across x = 0 (for the Teal side)
local function mirrorVector(vector: Vector3): Vector3
	return Vector3.new(-vector.X, vector.Y, vector.Z)
end

local MIRROR_DOOR = { ["+x"] = "-x", ["-x"] = "+x", ["+z"] = "+z", ["-z"] = "-z" }

local function mirrorSpec(spec)
	local copy = table.clone(spec)
	if copy.pos then
		copy.pos = mirrorVector(copy.pos)
	end
	if copy.from then
		copy.from = mirrorVector(copy.from)
		copy.to = mirrorVector(copy.to)
	end
	if copy.rot then
		copy.rot = -copy.rot
	end
	if copy.door then
		copy.door = MIRROR_DOOR[copy.door]
	end
	return copy
end

---------------------------------------------------------------------------
-- Lighting
---------------------------------------------------------------------------

local function setupLighting()
	Lighting.ClockTime = 17.3
	Lighting.GeographicLatitude = 24.7
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(85, 66, 52)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 122, 98)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 205, 160)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.4
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.3

	for _, child in Lighting:GetChildren() do
		if child:IsA("Atmosphere") or child:IsA("Sky") or child:IsA("PostEffect") then
			child:Destroy()
		end
	end

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.33
	atmosphere.Offset = 0.2
	atmosphere.Color = Color3.fromRGB(255, 205, 160)
	atmosphere.Decay = Color3.fromRGB(190, 120, 80)
	atmosphere.Glare = 0.5
	atmosphere.Haze = 1.6
	atmosphere.Parent = Lighting

	local sky = Instance.new("Sky")
	sky.SunAngularSize = 14
	sky.Parent = Lighting

	local color = Instance.new("ColorCorrectionEffect")
	color.Brightness = 0.02
	color.Contrast = 0.08
	color.Saturation = 0.12
	color.TintColor = Color3.fromRGB(255, 242, 228)
	color.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.6
	bloom.Size = 24
	bloom.Threshold = 1.6
	bloom.Parent = Lighting

	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.06
	rays.Spread = 0.8
	rays.Parent = Lighting
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------

local function buildPoint(parent)
	local center = MapLayout.PointPosition
	local radius = Config.PointRadius
	local ring = makePart(parent, CFrame.new(center + Vector3.new(0, 0.3, 0)) * CYLINDER_UP, Vector3.new(0.6, radius * 2 + 2, radius * 2 + 2), Enum.Material.Neon, Color3.new(1, 1, 1), {
		Shape = Enum.PartType.Cylinder,
		Name = "PointRing",
	})
	makePart(parent, CFrame.new(center + Vector3.new(0, 0.4, 0)) * CYLINDER_UP, Vector3.new(0.8, radius * 2, radius * 2), Enum.Material.Limestone, C.Stone, {
		Shape = Enum.PartType.Cylinder,
		Name = "PointBase",
	})
	-- Star pattern on the platform
	for i = 0, 3 do
		decor(parent, CFrame.new(center + Vector3.new(0, 0.82, 0)) * CFrame.Angles(0, math.rad(i * 45), 0), Vector3.new(radius * 1.4, 0.05, 1), Enum.Material.Sandstone, C.MudDark)
	end
	-- Flag pole and banner
	makePart(parent, CFrame.new(center + Vector3.new(0, 9, 0)) * CYLINDER_UP, Vector3.new(18, 0.6, 0.6), Enum.Material.Wood, C.Wood, {
		Shape = Enum.PartType.Cylinder,
	})
	local flag = decor(parent, CFrame.new(center + Vector3.new(2.6, 16, 0)), Vector3.new(5, 3, 0.15), Enum.Material.Fabric, Color3.new(1, 1, 1), {
		Name = "PointFlag",
	})
	local light = Instance.new("PointLight")
	light.Range = 30
	light.Brightness = 1.5
	light.Color = Color3.new(1, 1, 1)
	light.Name = "PointLight"
	light.Parent = ring
	return ring, flag
end

local function buildSpawn(parent, teamInfo, mirrored: boolean)
	local spawn = MapLayout.Spawn
	local function at(vector)
		return if mirrored then mirrorVector(vector) else vector
	end

	local location = Instance.new("SpawnLocation")
	location.Name = teamInfo.name .. "Spawn"
	location.Anchored = true
	location.Size = Vector3.new(12, 1.2, 12)
	location.CFrame = CFrame.new(at(spawn.spawnPosition))
	location.Material = Enum.Material.Neon
	location.Color = teamInfo.color
	location.Transparency = 0.4
	location.TeamColor = teamInfo.brickColor
	location.Neutral = false
	location.AllowTeamChangeOnTouch = false
	location.Duration = 0
	location.Parent = parent

	local door = makePart(parent, CFrame.new(at(spawn.doorPosition)), spawn.doorSize, Enum.Material.ForceField, teamInfo.color, {
		Name = teamInfo.name .. "Door",
	})

	-- Team banners on the fort
	for _, z in { -6, 6 } do
		decor(parent, CFrame.new(at(spawn.doorPosition + Vector3.new(-0.3, 9, z))), Vector3.new(0.2, 6, 3), Enum.Material.Fabric, teamInfo.color)
	end

	return {
		region = CFrame.new(at(spawn.roomCenter + Vector3.new(0, spawn.roomSize.Y / 2, 0))),
		regionSize = spawn.roomSize,
		door = door,
		location = location,
	}
end

function MapBuilder.build()
	local existing = Workspace:FindFirstChild("Diriyah")
	if existing then
		existing:Destroy()
	end
	-- Remove the default template pieces (a neutral SpawnLocation would let anyone spawn there)
	for _, child in Workspace:GetChildren() do
		if child.Name == "Baseplate" or child:IsA("SpawnLocation") then
			child:Destroy()
		end
	end

	local map = Instance.new("Folder")
	map.Name = "Diriyah"

	for _, ground in MapLayout.Ground do
		makePart(map, CFrame.new(ground.pos), ground.size, materialOf(ground.material), ground.color)
	end
	for _, spec in MapLayout.Center do
		buildSpec(map, spec)
	end
	for _, spec in MapLayout.Half do
		buildSpec(map, spec)
		buildSpec(map, mirrorSpec(spec))
	end

	local ring, flag = buildPoint(map)

	local spawns = {}
	local doors = {}
	for index, teamInfo in Config.Teams do
		local info = buildSpawn(map, teamInfo, index == 2)
		spawns[teamInfo.name] = info
		doors[teamInfo.name] = info.door
	end

	local healthPacks = {}
	for _, pack in MapLayout.HealthPacks do
		table.insert(healthPacks, { position = pack.pos, big = pack.big })
		table.insert(healthPacks, { position = mirrorVector(pack.pos), big = pack.big })
	end

	local dummySpots = {}
	for _, dummy in MapLayout.Dummies do
		table.insert(dummySpots, { position = dummy.pos, patrol = dummy.patrol, team = "Dummy" })
	end
	for _, position in MapLayout.AllyDummies do
		table.insert(dummySpots, { position = position, team = Config.Teams[1].name })
		table.insert(dummySpots, { position = mirrorVector(position), team = Config.Teams[2].name })
	end

	map.Parent = Workspace
	setupLighting()

	return {
		folder = map,
		point = MapLayout.PointPosition,
		pointRing = ring,
		pointFlag = flag,
		spawns = spawns,
		doors = doors,
		healthPacks = healthPacks,
		dummySpots = dummySpots,
	}
end

return MapBuilder
