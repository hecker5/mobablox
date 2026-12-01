--!nocheck
-- Roblox Studio (Edit) helper: turns an imported hero FBX (Workspace.<Hero>, from
-- File > Import 3D of assets/export/<Hero>.fbx) into ReplicatedStorage/KafuAssets/<Hero>.
--
-- Install it once as a ModuleScript (ServerStorage.KafuSetup), then for each hero run
--   require(game.ServerStorage.KafuSetup)(HERO, D, ROOT, WEAPON_MAIN, DEFAULT_FORM)
-- with the data printed by:  python tools/rig_to_lua.py assets/export/<Hero>_rig.json
--
-- D[part] = { k = "body" | "accessory" | "weapon", a = accessory attachment, c = centre,
--             t = { {attachmentName, position, rotationDegrees}, ... }, glow = {r,g,b}?, form = "Name"? }
-- Positions are Blender studs (z up, the hero faces -Y); Roblox = (-x, z, y) + an offset found here.

return function(HERO, D, ROOT, WEAPON_MAIN, DEFAULT_FORM)
	local RS = game:GetService("ReplicatedStorage")
	local src = workspace:FindFirstChild(HERO)
	assert(src, "imported " .. HERO .. " model not found in Workspace")

	-- The importer reads the FBX in centimetres: scale back to studs
	local function M(v)
		return Vector3.new(-v[1], v[3], v[2])
	end
	local meshes = {}
	for _, d in src:GetDescendants() do
		if d:IsA("MeshPart") then
			local name = d.Name:gsub("%.%d+$", "")
			if D[name] then
				d.Name = name
				meshes[name] = d
			end
		end
	end
	local a, b = next(meshes)
	local second = next(meshes, a)
	local spanStuds = (M(D[a].c) - M(D[second].c)).Magnitude
	local spanNow = (b.Position - meshes[second].Position).Magnitude
	src:ScaleTo(src:GetScale() * spanStuds / spanNow)

	-- Offset between Blender studs and where the model now sits
	local sum, n = Vector3.zero, 0
	for name, p in meshes do
		sum += p.Position - M(D[name].c)
		n += 1
	end
	local T = sum / n
	local fitError = 0
	for name, p in meshes do
		fitError = math.max(fitError, (p.Position - (M(D[name].c) + T)).Magnitude)
	end

	local folder = RS:FindFirstChild("KafuAssets") or Instance.new("Folder")
	folder.Name = "KafuAssets"
	folder.Parent = RS
	local old = folder:FindFirstChild(HERO)
	if old then
		old:Destroy()
	end
	local heroFolder = Instance.new("Folder")
	heroFolder.Name = HERO
	local body = Instance.new("Model")
	body.Name = "Body"
	body.Parent = heroFolder
	local weapon = Instance.new("Model")
	weapon.Name = "Weapon"
	weapon.Parent = heroFolder
	if DEFAULT_FORM then
		weapon:SetAttribute("DefaultForm", DEFAULT_FORM)
	end

	local function addAttachments(part, list)
		for _, at in list do
			local att = Instance.new("Attachment")
			att.Name = at[1]
			local r = at[3]
			local world = CFrame.new(M(at[2]) + T) * CFrame.Angles(math.rad(r[1]), math.rad(r[2]), math.rad(r[3]))
			att.CFrame = part.CFrame:ToObjectSpace(world)
			att.Parent = part
		end
	end

	local counts = { body = 0, accessory = 0, weapon = 0 }
	for name, p in meshes do
		local info = D[name]
		p.Anchored = false
		p.CanCollide = false
		if info.glow then
			p.Material = Enum.Material.Neon
			p.TextureID = ""
			p.Color = Color3.fromRGB(info.glow[1], info.glow[2], info.glow[3])
			p:SetAttribute("Glow", true)
			p.CastShadow = false
		end
		if info.form then
			p:SetAttribute("Form", info.form)
		end
		if info.k == "body" then
			p.CanQuery = true
			p.Parent = body
			addAttachments(p, info.t)
		elseif info.k == "accessory" then
			local acc = Instance.new("Accessory")
			acc.Name = name
			p.Name = "Handle"
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			addAttachments(p, info.t)
			p.Parent = acc
			acc.Parent = body
		else
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.Parent = weapon
			addAttachments(p, info.t)
		end
		counts[info.k] += 1
	end
	local hum = Instance.new("Humanoid")
	hum.HipHeight = ROOT[3]
	hum.RigType = Enum.HumanoidRigType.R15
	hum.Parent = body

	heroFolder.Parent = folder
	src:Destroy()
	game:GetService("ChangeHistoryService"):SetWaypoint("KAFU: set up " .. HERO)
	return { hero = HERO, fitError = fitError, body = counts.body, accessories = counts.accessory, weapon = counts.weapon }
end
