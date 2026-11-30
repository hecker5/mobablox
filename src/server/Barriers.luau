-- Barrier shields (Tuwaiq's shield, Sarim's shield mode).
-- A barrier is a part welded in front of its owner. It blocks enemy shots
-- and has its own health. Each team's barriers live in their own folder so
-- that a team's own shots can pass through them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local EffectRemote = Remotes.get("Effect")

local Barriers = {}

local root = Instance.new("Folder")
root.Name = "KafuBarriers"
root.Parent = Workspace

local folders = {}
local byPart = {}

function Barriers.folderFor(team: string?)
	if not team then
		return nil
	end
	local folder = folders[team]
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = team
		folder.Parent = root
		folders[team] = folder
	end
	return folder
end

function Barriers.isBarrier(part: Instance?): boolean
	return part ~= nil and byPart[part] ~= nil
end

function Barriers.get(part: Instance)
	return byPart[part]
end

-- opts = { owner: Model, team: string, size: Vector3, distance: number, color: Color3,
--          health: number, maxHealth: number, onDamage: (barrier, amount) -> (), onBreak: (barrier) -> () }
function Barriers.create(opts)
	local ownerRoot = opts.owner:FindFirstChild("HumanoidRootPart")
	if not ownerRoot then
		return nil
	end

	local part = Instance.new("Part")
	part.Name = "Barrier"
	part.Size = opts.size
	part.Color = opts.color
	part.Material = Enum.Material.ForceField
	part.Transparency = 0
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = true
	part.Massless = true
	part.CastShadow = false
	part.Anchored = false

	local offset = CFrame.new(0, 0.5, -opts.distance)
	part.CFrame = ownerRoot.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0 = ownerRoot
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part

	-- Edge frame so the barrier is easy to see
	local edge = Instance.new("SelectionBox")
	edge.Adornee = part
	edge.Color3 = opts.color
	edge.LineThickness = 0.08
	edge.SurfaceTransparency = 1
	edge.Parent = part

	part:SetAttribute("Health", opts.health)
	part:SetAttribute("MaxHealth", opts.maxHealth)
	part.Parent = Barriers.folderFor(opts.team)

	local barrier = {
		part = part,
		health = opts.health,
		maxHealth = opts.maxHealth,
		team = opts.team,
		onDamage = opts.onDamage,
		onBreak = opts.onBreak,
	}
	byPart[part] = barrier
	return barrier
end

-- A barrier that stands in the world on its own (Dirgham's dome, Sakhr's rock wall).
-- opts = { team, cframe, size, shape ("Ball" | "Block"), color, material, health,
--          collide (blocks movement), onBreak }
function Barriers.createStatic(opts)
	local part = Instance.new("Part")
	part.Name = "StaticBarrier"
	part.Anchored = true
	part.Shape = if opts.shape == "Ball" then Enum.PartType.Ball else Enum.PartType.Block
	part.Size = opts.size
	part.CFrame = opts.cframe
	part.Color = opts.color
	part.Material = opts.material or Enum.Material.ForceField
	part.Transparency = opts.transparency or 0
	part.CanCollide = opts.collide == true
	part.CanTouch = false
	part.CanQuery = true
	part.CastShadow = opts.collide == true
	part:SetAttribute("Health", opts.health)
	part:SetAttribute("MaxHealth", opts.health)
	part:SetAttribute("Static", true)
	part.Parent = Barriers.folderFor(opts.team)

	local barrier = {
		part = part,
		health = opts.health,
		maxHealth = opts.health,
		team = opts.team,
		onBreak = opts.onBreak,
	}
	byPart[part] = barrier
	return barrier
end

function Barriers.remove(barrier)
	if not barrier then
		return
	end
	if not byPart[barrier.part] then
		return
	end
	byPart[barrier.part] = nil
	barrier.part:Destroy()
end

-- Returns damage absorbed. position (optional) shows a ripple where it was hit.
function Barriers.damage(part: Instance, amount: number, position: Vector3?): number
	local barrier = byPart[part]
	if not barrier or amount <= 0 then
		return 0
	end
	if position and os.clock() - (barrier.lastRipple or 0) > 0.12 then
		barrier.lastRipple = os.clock()
		EffectRemote:FireAllClients("BarrierHit", { position = position, color = part.Color })
	end
	local absorbed = math.min(barrier.health, amount)
	barrier.health -= absorbed
	part:SetAttribute("Health", barrier.health)
	if barrier.onDamage then
		barrier.onDamage(barrier, absorbed)
	end
	if barrier.health <= 0 then
		Barriers.remove(barrier)
		if barrier.onBreak then
			barrier.onBreak(barrier)
		end
	end
	return absorbed
end

return Barriers
