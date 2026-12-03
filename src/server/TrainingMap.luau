--!nocheck
-- The Najdi training map: plain Parts + clones of the mesh kit, from Shared.Maps.TrainingLayout
-- (made by tools/map_to_lua.py from the Blender export) and ReplicatedStorage.KafuMaps.Training.Kit
-- (imported once; tools/studio/setup_map_kit.luau). Also sets the dusk (maghrib) lighting.
--
-- Layout data is in Blender coordinates (studs, z up, +y north): Roblox = (-x, z, y),
-- rot / facing = degrees about Blender +Z.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local TrainingMap = {}

-- The whole map is built bigger than the Blender layout so the heroes don't look like giants
-- next to the houses (Phase 4b: x1.5). Everything placed from the layout scales with it:
-- positions, part sizes, kit pieces, light ranges, markers and paths.
local S = 1.5
TrainingMap.SCALE = S

-- Fort yard in Blender coordinates (inside the outer wall faces) and the floor height
local YARD_X, YARD_Y = 110, 80

local function M(v)
	return Vector3.new(-v[1], v[3], v[2]) * S
end
TrainingMap.toRoblox = M

-- Position + rotation about the vertical axis (Blender rot r == Roblox Angles(0, r, 0))
function TrainingMap.cframe(pos, rotDeg)
	return CFrame.new(M(pos)) * CFrame.Angles(0, math.rad(rotDeg or 0), 0)
end

-- A marker's facing f looks along Blender (-sin f, cos f): facing 0 looks north
function TrainingMap.facingCFrame(pos, facingDeg)
	return CFrame.new(M(pos)) * CFrame.Angles(0, math.rad(facingDeg or 0) + math.pi, 0)
end

local function color(rgb)
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function makePart(L, p)
	local mat = L.materials[p.mat]
	local part = Instance.new(p.kind == "wedge" and "WedgePart" or "Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material[mat.roblox]
	part.Color = color(mat.rgb)
	part.Name = p.mat
	local cf = TrainingMap.cframe(p.pos, p.rot)
	if p.kind == "cyl" then
		-- Roblox cylinders run along X: stand it up
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(p.size[3], p.size[1], p.size[2]) * S
		cf *= CFrame.Angles(0, 0, math.pi / 2)
	else
		part.Size = Vector3.new(p.size[1], p.size[3], p.size[2]) * S
	end
	part.CFrame = cf
	return part
end

local function placePiece(kit, inst)
	local src = kit:FindFirstChild(inst.piece)
	if not src then
		return nil
	end
	-- Kit parts sit around the world origin (= the piece origin) and are axis-aligned, so
	-- each one is placed from its own position: no reliance on the model's saved pivot
	-- (the place file round trip can drop it), and a per-axis scale stays exact.
	local model = src:Clone()
	local root = TrainingMap.cframe(inst.pos, inst.rot)
	local sc = inst.scale
	local s = (sc and Vector3.new(sc[1], sc[3], sc[2]) or Vector3.one) * S
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local p = d.Position
			d.Size *= s
			d.CFrame = root * CFrame.new(p * s)
		elseif d:IsA("Attachment") then
			d.Position *= s
		elseif d:IsA("Light") then
			d.Range = math.min(d.Range * S, 60)
		elseif d:IsA("ParticleEmitter") then
			local keys = {}
			for _, k in d.Size.Keypoints do
				table.insert(keys, NumberSequenceKeypoint.new(k.Time, k.Value * S, k.Envelope * S))
			end
			d.Size = NumberSequence.new(keys)
		end
	end
	model.WorldPivot = root
	return model
end

-- Builds the map under `parent` (default Workspace). Yields between chunks.
function TrainingMap.build(parent)
	local L = require(ReplicatedStorage.Shared.Maps.TrainingLayout)
	local kit = ReplicatedStorage:WaitForChild("KafuMaps"):WaitForChild("Training"):WaitForChild("Kit")

	local folder = Instance.new("Folder")
	folder.Name = "TrainingMap"
	local partsFolder = Instance.new("Folder")
	partsFolder.Name = "Parts"
	local propsFolder = Instance.new("Folder")
	propsFolder.Name = "Props"
	partsFolder.Parent = folder
	propsFolder.Parent = folder
	folder.Parent = parent or workspace

	-- Chunks are built outside the DataModel and parented in one go (cheap per chunk)
	local chunk = Instance.new("Folder")
	local function flush(into, i)
		chunk.Name = "Chunk" .. i
		chunk.Parent = into
		chunk = Instance.new("Folder")
		task.wait()
	end

	for i, p in L.parts do
		makePart(L, p).Parent = chunk
		if i % 100 == 0 then
			flush(partsFolder, i)
		end
	end
	flush(partsFolder, #L.parts)

	local missing = {}
	for i, inst in L.instances do
		local model = placePiece(kit, inst)
		if model then
			model.Parent = chunk
		else
			missing[inst.piece] = true
		end
		if i % 100 == 0 then
			flush(propsFolder, i)
		end
	end
	flush(propsFolder, #L.instances)
	for name in missing do
		warn("[TrainingMap] kit piece missing: " .. name)
	end

	-- Invisible boundary walls just outside the fort walls, tall enough that no dash, leap or
	-- ultimate gets over them. They block movement only (no hits, no touch).
	local bounds = Instance.new("Folder")
	bounds.Name = "Bounds"
	local thick, height = 6, 600
	local bx, by = (YARD_X + 3) * S, (YARD_Y + 3) * S
	for _, w in {
		{ Vector3.new(bx + thick / 2, 0, 0), Vector3.new(thick, height, by * 2 + thick * 2) },
		{ Vector3.new(-bx - thick / 2, 0, 0), Vector3.new(thick, height, by * 2 + thick * 2) },
		{ Vector3.new(0, 0, by + thick / 2), Vector3.new(bx * 2 + thick * 2, height, thick) },
		{ Vector3.new(0, 0, -by - thick / 2), Vector3.new(bx * 2 + thick * 2, height, thick) },
	} do
		local wall = Instance.new("Part")
		wall.Name = "BoundaryWall"
		wall.Anchored = true
		wall.CanCollide = true
		wall.CanQuery = false
		wall.CanTouch = false
		wall.Transparency = 1
		wall.CastShadow = false
		wall.Size = w[2]
		wall.CFrame = CFrame.new(w[1] + Vector3.new(0, height / 2 - 20, 0))
		wall.Parent = bounds
	end
	bounds.Parent = folder

	-- Markers in Roblox space, for the training code
	local markers = {}
	for kind, list in L.markers do
		markers[kind] = {}
		for _, m in list do
			local r = table.clone(m)
			r.position = M(m.pos)
			r.cframe = TrainingMap.facingCFrame(m.pos, m.facing or 0)
			if m.path then
				r.path = {}
				for _, q in m.path do
					table.insert(r.path, M(q))
				end
			end
			table.insert(markers[kind], r)
		end
	end
	-- Anyone outside this box (or under the floor) goes back to the spawn
	local limits = { halfX = bx + 12, halfZ = by + 12, minY = -25 }
	return { folder = folder, markers = markers, limits = limits }
end

-- What MatchService needs (same shape as MapBuilder.build): the spawn in the courtyard,
-- the capture point (decoration in training), and training dummies from the markers. A first pass: the
-- dummies use the existing spawner (static, back-and-forth patrols, allies that bleed); the
-- shooters, pop-up aim drill, rail cart and per-pad health come with the training wiring.
function TrainingMap.matchInfo(info)
	local Config = require(ReplicatedStorage.Shared.Config)
	local folder = info.folder
	local mk = info.markers

	-- Spawn courtyard (Blender x -22..22, y -74..-48). Training is solo, so only the first
	-- team gets a spawn (a second team's spawn here would count as an enemy spawn room).
	local spawnPos = mk.spawn[1].position
	local region = CFrame.new(M({ 0, -61, 5 }))
	local regionSize = Vector3.new(44, 10, 26) * S
	local spawns = {}
	for _, teamInfo in { Config.Teams[1] } do
		local location = Instance.new("SpawnLocation")
		location.Name = teamInfo.name .. "Spawn"
		location.Anchored = true
		location.Size = Vector3.new(6, 0.4, 6)
		location.CFrame = CFrame.new(spawnPos + Vector3.new(0, 0.2, 0))
		location.Transparency = 1
		location.CanCollide = false
		location.TeamColor = teamInfo.brickColor
		location.Neutral = false
		location.AllowTeamChangeOnTouch = false
		location.Duration = 0
		location.Parent = folder
		spawns[teamInfo.name] = { region = region, regionSize = regionSize, location = location }
	end

	-- Capture point: the ring's glowing band shows the owner's colour
	local point = mk.capture_point[1].position
	local ring
	for _, d in folder:GetDescendants() do
		if d:IsA("Model") and d.Name == "capture_ring" then
			ring = d:FindFirstChild("Turquoise")
			break
		end
	end
	local flag = Instance.new("Part")
	flag.Name = "PointFlag"
	flag.Anchored = true
	flag.CanCollide = false
	flag.CanQuery = false
	flag.Transparency = 1
	flag.Size = Vector3.new(1, 1, 1)
	flag.CFrame = CFrame.new(point + Vector3.new(0, 12, 0))
	flag.Parent = folder

	-- The dummies, targets and stations are wired by TrainingService from the markers
	local dummySpots = {}

	return {
		mode = "Training", -- solo practice: no rounds, timer or capture
		folder = folder,
		point = point,
		pointRing = ring or flag,
		pointFlag = flag,
		spawns = spawns,
		doors = {},
		healthPacks = {},
		dummySpots = dummySpots,
	}
end

-- Lighting presets live in Shared.Maps.TrainingLighting (the client switches them from the
-- menu settings: maghrib / isha). The server sets maghrib.
function TrainingMap.applyLighting(name)
	require(ReplicatedStorage.Shared.Maps.TrainingLighting).apply(name or "Maghrib")
end

return TrainingMap
