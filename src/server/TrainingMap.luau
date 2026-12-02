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

local function M(v)
	return Vector3.new(-v[1], v[3], v[2])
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
		part.Size = Vector3.new(p.size[3], p.size[1], p.size[2])
		cf *= CFrame.Angles(0, 0, math.pi / 2)
	else
		part.Size = Vector3.new(p.size[1], p.size[3], p.size[2])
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
	local s = sc and Vector3.new(sc[1], sc[3], sc[2]) or Vector3.one
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local p = d.Position
			if sc then
				d.Size *= s
			end
			d.CFrame = root * CFrame.new(p * s)
		elseif sc and d:IsA("Attachment") then
			d.Position *= s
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
	return { folder = folder, markers = markers }
end

-- Dusk just after maghrib: a low warm sun with long shadows, orange-to-violet sky, warm lanterns.
-- Lighting.LightingStyle = Realistic + PrioritizeLightingQuality (the old Technology = Future)
-- are set in the place file by tools/build_place.py; scripts can't change them.
TrainingMap.DUSK = {
	ClockTime = 17.85, -- the sun just above the horizon (it sets toward Roblox -X)
	GeographicLatitude = 24.7,
	Brightness = 1.3,
	Ambient = Color3.fromRGB(52, 40, 62),
	OutdoorAmbient = Color3.fromRGB(124, 100, 124),
	ColorShift_Top = Color3.fromRGB(255, 150, 90),
	ColorShift_Bottom = Color3.fromRGB(60, 40, 70),
	EnvironmentDiffuseScale = 1,
	EnvironmentSpecularScale = 0.6,
	ShadowSoftness = 0.15,
	ExposureCompensation = -0.25,
	GlobalShadows = true,
	FogEnd = 100000,
}

local function effect(class, name, props)
	local e = Lighting:FindFirstChild(name)
	if not (e and e:IsA(class)) then
		if e then
			e:Destroy()
		end
		e = Instance.new(class)
		e.Name = name
		e.Parent = Lighting
	end
	for k, v in props do
		e[k] = v
	end
	return e
end

function TrainingMap.applyLighting(preset)
	preset = preset or TrainingMap.DUSK
	for k, v in preset do
		Lighting[k] = v
	end
	-- Smaller sun disc, stars coming out; the sky keeps Roblox's default textures
	effect("Sky", "KafuSky", {
		SunAngularSize = 14,
		MoonAngularSize = 3,
		StarCount = 2500,
		CelestialBodiesShown = true,
	})
	-- Orange glow around the sun, violet away from it
	effect("Atmosphere", "KafuAtmosphere", {
		Density = 0.3,
		Offset = 0.25,
		Color = Color3.fromRGB(255, 150, 96),
		Decay = Color3.fromRGB(92, 58, 140),
		Glare = 2.2,
		Haze = 1.2,
	})
	effect("ColorCorrectionEffect", "KafuGrade", {
		Brightness = 0,
		Contrast = 0.15,
		Saturation = 0,
		TintColor = Color3.fromRGB(255, 232, 228),
	})
	effect("BloomEffect", "KafuBloom", {
		Intensity = 0.55,
		Size = 26,
		Threshold = 1.5,
	})
	effect("SunRaysEffect", "KafuSunRays", {
		Intensity = 0.05,
		Spread = 0.55,
	})
end

return TrainingMap
