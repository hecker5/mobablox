-- Weapon-true melee hits. The server rebuilds where the weapon is during a
-- swing from the same animation data the clients play (SwingStyles), starting
-- from the attacker's root part, and checks the blade (TrailA -> TrailB on the
-- weapon handle, or the left fist) against enemy bodies every frame of the
-- swing's active window.
--
-- Joint math (same as WeaponAnimator):
--   Part1 = Part0 * C0 * offset * Transform * C1^-1          (Motor6D)
--   Part1 = Part0 * A0 * offset * Transform * A1^-1          (AnimationConstraint)
--   Handle = Hand * Grip.C0 * Grip.C1^-1 * G
-- Melee swings force the HOLD transforms on the client, so the server can use
-- them here too.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local SwingStyles = require(Shared.SwingStyles)

local Barriers = require(script.Parent.Barriers)
local CombatService = require(script.Parent.CombatService)

local MeleeSweep = {}

local ID = CFrame.identity
local HOLD = SwingStyles.HOLD

-- Which offset field moves which joint
local JOINT_FIELD = {
	RightShoulder = "R",
	LeftShoulder = "L",
	Waist = "W",
	Neck = "N",
}

---------------------------------------------------------------------------
-- Forward kinematics
---------------------------------------------------------------------------

-- The joint that attaches `part` to its parent part, or nil.
local function jointOf(part: BasePart)
	for _, child in part:GetChildren() do
		if child:IsA("Motor6D") and child.Part1 == part and child.Part0 then
			return child, child.Part0
		elseif child:IsA("AnimationConstraint") then
			local a0, a1 = child.Attachment0, child.Attachment1
			if a0 and a1 and a1.Parent == part and a0.Parent and a0.Parent:IsA("BasePart") then
				return child, a0.Parent
			end
		end
	end
	return nil
end

local function jointFrames(joint)
	if joint:IsA("Motor6D") then
		return joint.C0, joint.C1
	end
	return joint.Attachment0.CFrame, joint.Attachment1.CFrame
end

-- World CFrame of `part` with the swing offsets applied, solved up to the root.
local function solve(part: BasePart, root: BasePart, offsets, useHold: boolean, cache)
	if part == root then
		return root.CFrame
	end
	local cached = cache[part]
	if cached then
		return cached
	end
	local joint, parent = jointOf(part)
	if not joint then
		return part.CFrame
	end
	local c0, c1 = jointFrames(joint)
	local field = JOINT_FIELD[joint.Name]
	local offset = if field then offsets[field] else ID
	local transform = if useHold then (HOLD[joint.Name] or ID) else ID
	local result = solve(parent, root, offsets, useHold, cache) * c0 * offset * transform * c1:Inverse()
	cache[part] = result
	return result
end

-- The striking segment (base -> tip) in world space, for a character, style and t.
-- fromGrip: the segment starts at the hand (the whole weapon hits, e.g. a spear shaft).
-- Returns nil if the character has no weapon / hand to strike with.
function MeleeSweep.segment(character: Model, style, t: number, fromGrip: boolean?): (Vector3?, Vector3?)
	local root = CombatService.getRoot(character)
	if not root then
		return nil
	end
	local offsets = SwingStyles.sample(style, t)
	local cache = {}
	if style.limb == "Left" then
		local hand = character:FindFirstChild("LeftHand")
		if not hand then
			return nil
		end
		local cf = solve(hand, root, offsets, style.hold == true, cache)
		-- From the wrist to just past the knuckles
		local down = -cf.UpVector
		local reach = hand.Size.Y * 0.5 + 0.35
		return cf.Position - down * 0.3, cf.Position + down * reach
	end
	local hand = character:FindFirstChild("RightHand")
	local tool = character:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	local grip = hand and hand:FindFirstChild("RightGrip")
	if not hand or not handle or not grip then
		return nil
	end
	local handCF = solve(hand, root, offsets, style.hold == true, cache)
	local handleCF = handCF * grip.C0 * grip.C1:Inverse() * offsets.G
	local a, b = handle:FindFirstChild("TrailA"), handle:FindFirstChild("TrailB")
	if a and b then
		return if fromGrip then handleCF.Position else handleCF * b.Position, handleCF * a.Position
	end
	-- No markers: the handle itself
	return handleCF.Position, handleCF.Position + handleCF.UpVector * 2
end

---------------------------------------------------------------------------
-- Overlap tests
---------------------------------------------------------------------------

local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include

-- Parts overlapping a capsule-ish box around the segment a -> b.
local function partsAlong(a: Vector3, b: Vector3, radius: number, include)
	local offset = b - a
	local length = offset.Magnitude
	local center = (a + b) / 2
	local cf = if length > 0.01 then CFrame.lookAt(center, b) else CFrame.new(center)
	overlapParams.FilterDescendantsInstances = include
	return Workspace:GetPartBoundsInBox(cf, Vector3.new(radius * 2, radius * 2, length + radius * 2), overlapParams)
end

local function closestOnSegment(a: Vector3, b: Vector3, point: Vector3): (Vector3, number)
	local ab = b - a
	local lengthSq = ab:Dot(ab)
	if lengthSq < 1e-6 then
		return a, 0
	end
	local t = math.clamp((point - a):Dot(ab) / lengthSq, 0, 1)
	return a + ab * t, t
end

---------------------------------------------------------------------------
-- Running a sweep
---------------------------------------------------------------------------

local active = {}

-- opts = {
--   character, team, style (table), duration, started (server time the swing began),
--   radius, hitStop (seconds the swing pauses on the first hit), fromGrip,
--   onHit(target, contact: Vector3, alongBlade: 0..1),
--   onBarrier(part, contact), onOpen() (when the active window opens),
-- }
function MeleeSweep.start(opts)
	local sweep = {
		opts = opts,
		hit = {},
		hitBarrier = false,
		lastT = nil,
		opened = false,
		paused = 0,
	}
	table.insert(active, sweep)
	return sweep
end

function MeleeSweep.cancelFor(character: Model)
	for i = #active, 1, -1 do
		if active[i].opts.character == character then
			table.remove(active, i)
		end
	end
end

local function targets(sweep)
	local opts = sweep.opts
	local list = {}
	for _, unit in CombatService.enemiesOf(opts.team) do
		if not sweep.hit[unit] then
			table.insert(list, unit)
		end
	end
	if not sweep.hitBarrier then
		for _, team in Config.Teams or {} do
			local name = if type(team) == "table" then team.name else team
			if name ~= opts.team then
				local folder = Barriers.folderFor(name)
				if folder then
					table.insert(list, folder)
				end
			end
		end
	end
	return list
end

-- Nothing solid between the attacker's chest and the contact point
local function clearPath(sweep, contact: Vector3, target: Instance?): boolean
	local opts = sweep.opts
	local root = CombatService.getRoot(opts.character)
	if not root then
		return false
	end
	local from = root.Position + Vector3.new(0, 1.2, 0)
	local offset = contact - from
	if offset.Magnitude < 1 then
		return true
	end
	local ignore = { opts.character }
	for _, unit in CombatService.units() do
		table.insert(ignore, unit)
	end
	local hit = CombatService.raycast(from, offset, opts.team, ignore)
	if not hit then
		return true
	end
	if target and hit.part:IsDescendantOf(target) then
		return true
	end
	return (hit.position - contact).Magnitude < 0.6
end

local function test(sweep, a: Vector3, b: Vector3)
	local opts = sweep.opts
	local include = targets(sweep)
	if #include == 0 then
		return false
	end
	local anyHit = false
	for _, part in partsAlong(a, b, opts.radius, include) do
		if part.Name ~= "HumanoidRootPart" then
			if Barriers.isBarrier(part) then
				if not sweep.hitBarrier then
					local contact = closestOnSegment(a, b, part.Position)
					if clearPath(sweep, contact, part) then
						sweep.hitBarrier = true
						if opts.onBarrier then
							opts.onBarrier(part, contact)
						end
					end
				end
			else
				local model = CombatService.modelFromPart(part)
				if model and not sweep.hit[model] and CombatService.isEnemy(opts.team, model) then
					local contact, along = closestOnSegment(a, b, part.Position)
					if clearPath(sweep, contact, model) then
						sweep.hit[model] = true
						anyHit = true
						opts.onHit(model, contact, along)
					end
				end
			end
		end
	end
	return anyHit
end

local function step(sweep, now: number): boolean
	local opts = sweep.opts
	local character = opts.character
	if not CombatService.isAlive(character) then
		return false
	end
	local style = opts.style
	local window = style.active or { 0, 1 }
	local t = math.clamp((now - opts.started - sweep.paused) / opts.duration, 0, 1)
	if t < window[1] then
		return true
	end
	if not sweep.opened then
		sweep.opened = true
		if opts.onOpen then
			opts.onOpen()
		end
	end
	local from = math.max(sweep.lastT or window[1], window[1])
	local to = math.min(t, window[2])
	if to >= from then
		-- Sub-steps so a fast blade never skips over a target
		local a0, b0 = MeleeSweep.segment(character, style, from, opts.fromGrip)
		if not a0 then
			return false
		end
		local a1, b1 = MeleeSweep.segment(character, style, to, opts.fromGrip)
		local travel = math.max((b1 - b0).Magnitude, (a1 - a0).Magnitude)
		local count = math.clamp(math.ceil(travel / math.max(opts.radius, 0.5)), 1, 12)
		for i = 0, count do
			local s = from + (to - from) * i / count
			local a, b
			if i == 0 then
				a, b = a0, b0
			elseif i == count then
				a, b = a1, b1
			else
				a, b = MeleeSweep.segment(character, style, s, opts.fromGrip)
			end
			if test(sweep, a, b) and opts.hitStop and sweep.paused == 0 then
				-- The attacker's swing freezes for a moment on the first hit
				sweep.paused = opts.hitStop
			end
		end
	end
	sweep.lastT = to
	return t < window[2]
end

RunService.Heartbeat:Connect(function()
	if #active == 0 then
		return
	end
	local now = CombatService.now()
	for i = #active, 1, -1 do
		local sweep = active[i]
		local ok, keep = pcall(step, sweep, now)
		if not ok then
			warn("[KAFU] melee sweep error:", keep)
			keep = false
		end
		if not keep then
			table.remove(active, i)
		end
	end
end)

return MeleeSweep
