--!nocheck
-- Roblox Studio (Edit) helper: turns an imported map kit FBX (Workspace.<Map>Kit, from
-- File > Import 3D of assets/export/maps/<Map>Kit.fbx) into ReplicatedStorage/KafuMaps/<Map>/Kit,
-- one Model per kit piece, built around the world origin (the piece's own origin in Blender).
--
-- Run it from the command bar (or the Studio MCP) once after the import:
--   require(<this as a ModuleScript>)(MAP, LAYOUT, TEXTURES)
--   MAP      = "Training"
--   LAYOUT   = require(ReplicatedStorage.Shared.Maps.TrainingLayout)   (tools/map_to_lua.py)
--   TEXTURES = { Sadu = "rbxassetid://..." }   material name -> uploaded image
--
-- The importer reads the FBX in centimetres, so every mesh is resized to the stud size the
-- layout records for it (centre + size per mesh, Blender axes; Roblox = (-x, z, y)).

-- Materials that never block players or shots (foliage, cloth, flames, glow)
local SOFT_MATERIALS = {
	PalmLeaf = true, PalmDry = true, Date = true, Shrub = true, Rope = true, Cloth = true, Sadu = true,
	Flame = true, FlameCore = true, Ember = true, LampGlow = true, Turquoise = true,
}
-- Pieces that are decoration only (or far outside the fort)
local SOFT_PIECES = {
	beam_end = true, beam_end_small = true, vents = true, window = true, banner = true, rug = true,
	rug_long = true, num_10 = true, num_20 = true, num_30 = true, num_50 = true, lantern_wall = true,
	lantern_hang = true, shrub = true, dune = true, mesa = true, capture_ring = true, flag_goal = true,
}
-- Collision shape per piece (everything else: Box)
local FIDELITY = {
	tower_round = "Default", canopy = "Default", canopy_big = "Default", pergola = "Default",
	lamp_post = "Default", brazier = "Default", brazier_low = "Default", well = "Default",
	jar_big = "Hull", jar_small = "Hull", basket = "Hull", rock1 = "Hull", rock2 = "Hull", rock3 = "Hull",
	palm_tall = "Hull", palm_mid = "Hull", palm_young = "Hull", cart = "Hull", mannequin = "Hull",
}
-- Only these lights cast shadows (Future lighting cost); the rest light without shadows
local SHADOW_PIECES = { brazier = true }
-- Lights fixed to a wall face (local +Y = out of the wall)
local WALL_LIGHT_PIECES = { lantern_wall = true }

return function(MAP, LAYOUT, TEXTURES)
	local RS = game:GetService("ReplicatedStorage")
	local CollectionService = game:GetService("CollectionService")
	local src = workspace:FindFirstChild(MAP .. "Kit")
	assert(src, "imported " .. MAP .. "Kit model not found in Workspace")
	TEXTURES = TEXTURES or {}

	local function M(v)
		return Vector3.new(-v[1], v[3], v[2])
	end
	local function S(v)
		return Vector3.new(math.max(math.abs(v[1]), 0.01), math.max(math.abs(v[3]), 0.01), math.max(math.abs(v[2]), 0.01))
	end

	local meshes = {}
	for _, d in src:GetDescendants() do
		if d:IsA("MeshPart") then
			meshes[(d.Name:gsub("%.%d+$", ""))] = d
		end
	end

	local maps = RS:FindFirstChild("KafuMaps") or Instance.new("Folder")
	maps.Name = "KafuMaps"
	maps.Parent = RS
	local old = maps:FindFirstChild(MAP)
	if old then
		old:Destroy()
	end
	local mapFolder = Instance.new("Folder")
	mapFolder.Name = MAP
	local kit = Instance.new("Folder")
	kit.Name = "Kit"
	kit.Parent = mapFolder

	local missing, made, lights = {}, 0, 0
	for pname, piece in LAYOUT.pieces do
		local model = Instance.new("Model")
		model.Name = pname
		local first
		for _, o in piece.objects do
			local mp = meshes[o.name]
			if not mp then
				table.insert(missing, o.name)
				continue
			end
			local mat = LAYOUT.materials[o.material]
			mp.Name = o.material
			mp.Anchored = true
			mp.Size = S(o.size)
			mp.CFrame = CFrame.new(M(o.center))
			mp.Material = Enum.Material[mat.roblox]
			mp.Color = Color3.fromRGB(mat.rgb[1], mat.rgb[2], mat.rgb[3])
			if TEXTURES[o.material] then
				mp.TextureID = TEXTURES[o.material]
				mp.Color = Color3.new(1, 1, 1)
			else
				mp.TextureID = ""
			end
			if mat.roblox == "Neon" then
				mp.CastShadow = false
			end
			local soft = SOFT_PIECES[pname] or SOFT_MATERIALS[o.material]
			if soft then
				mp.CanCollide = false
				mp.CanQuery = false
				mp.CanTouch = false
				pcall(function()
					mp.CollisionFidelity = Enum.CollisionFidelity.Box
				end)
			else
				mp.CanCollide = true
				mp.CanQuery = true
				mp.CanTouch = false
				local fid = FIDELITY[pname] or "Box"
				pcall(function()
					mp.CollisionFidelity = Enum.CollisionFidelity[fid]
				end)
			end
			mp.Parent = model
			first = first or mp
			made += 1
		end
		if first then
			for i, L in piece.lights do
				local att = Instance.new("Attachment")
				att.Name = "Light" .. i
				att.Parent = first
				att.WorldPosition = M(L.offset)
				-- Wall lanterns shine away from the wall only (a PointLight would leak through it)
				local light
				if WALL_LIGHT_PIECES[pname] then
					light = Instance.new("SpotLight")
					light.Face = Enum.NormalId.Back -- the piece's +Y (out of the wall) is Roblox +Z
					light.Angle = 150
				else
					light = Instance.new("PointLight")
				end
				-- Roblox's Realistic lighting wants stronger lights than the Blender preview
				local isFire = L.kind == "fire"
				light.Range = isFire and 28 or 20
				light.Brightness = isFire and 3 or 2.6
				light.Color = Color3.fromRGB(L.color[1], L.color[2], L.color[3])
				light.Shadows = SHADOW_PIECES[pname] == true
				light:SetAttribute("BaseBrightness", light.Brightness)
				light:SetAttribute("Kind", L.kind)
				if L.kind == "fire" then
					CollectionService:AddTag(light, "KafuFlame")
				end
				light.Parent = att
				lights += 1
			end
		end
		model.WorldPivot = CFrame.new()
		model.Parent = kit
	end

	mapFolder.Parent = maps
	src:Destroy()
	game:GetService("ChangeHistoryService"):SetWaypoint("KAFU: set up map kit " .. MAP)
	return { map = MAP, meshes = made, lights = lights, missing = missing }
end
