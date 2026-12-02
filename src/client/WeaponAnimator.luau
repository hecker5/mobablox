-- Procedural animations for weapons and abilities.
--
-- A Motor6D places Part1 at Part0 * C0 * Transform. Roblox's own animations
-- write Transform; we offset C0 (and the weapon grip's C1) for a moment and
-- then put it back. Newer avatars use AnimationConstraints instead of Motor6Ds;
-- for those we offset the joint's Attachment0, which plays the part of C0.
-- Every client animates every character locally, so this costs nothing on
-- the network.
--
-- The animation data lives in Shared/SwingStyles (the server uses it too, to
-- know where a melee weapon is during a swing).
--
-- Layers:  "holds" are poses kept while a key is held (shield up, scope);
--          one "one-shot" animation plays on top (a swing, a throw...);
--          a "react" layer adds a short flinch when the character is hit.
-- The original C0/C1 of each joint is stored as an attribute on the joint,
-- so it can never get lost or drift.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SwingStyles = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SwingStyles"))

local WeaponAnimator = {}

local ID = CFrame.identity
local FIELDS = SwingStyles.FIELDS
local STYLES = SwingStyles.Styles
local POSES = SwingStyles.Poses
local HOLD = SwingStyles.HOLD
local CHAIN = SwingStyles.CHAIN
local BLEND = 0.12
local HOLD_BLEND_IN = 0.06 -- seconds to blend into the melee hold pose

-- Styles that should not light up the weapon trail
local NO_TRAIL = {
	Recoil = true,
	BigRecoil = true,
	Release = true,
	Point = true,
	Place = true,
	Cast = true,
	Raise = true,
	StaffRaise = true,
	Roar = true,
	Rage = true,
	Lean = true,
	Slide = true,
}

local controllers = {} -- [model] = controller

---------------------------------------------------------------------------
-- Joints
---------------------------------------------------------------------------

local function findJoints(model: Model)
	local function child(parentName, name, fallbackParent, fallbackName)
		local parent = model:FindFirstChild(parentName)
		local joint = parent and parent:FindFirstChild(name)
		if not joint and fallbackParent then
			local other = model:FindFirstChild(fallbackParent)
			joint = other and other:FindFirstChild(fallbackName)
		end
		return joint
	end
	local hand = model:FindFirstChild("RightHand") or model:FindFirstChild("Right Arm")
	return {
		R = child("RightUpperArm", "RightShoulder", "Torso", "Right Shoulder"),
		L = child("LeftUpperArm", "LeftShoulder", "Torso", "Left Shoulder"),
		W = child("UpperTorso", "Waist"),
		N = child("Head", "Neck", "Torso", "Neck"),
		G = hand and hand:FindFirstChild("RightGrip"),
	}
end

-- R15 joints by name (for the hold pose), cached per controller
local JOINT_PARENTS = {
	RightShoulder = "RightUpperArm",
	RightElbow = "RightLowerArm",
	RightWrist = "RightHand",
	LeftShoulder = "LeftUpperArm",
	LeftElbow = "LeftLowerArm",
	LeftWrist = "LeftHand",
	Waist = "UpperTorso",
	Neck = "Head",
}

-- The joint's resting C0 (or the grip's C1, or a joint attachment's CFrame), saved once as an
-- attribute together with the character's scale, so it stays right after ScaleTo (Dirgham's rage).
local function baseOf(joint: Instance, property: string, scale: number): CFrame
	local attribute = "KafuBase" .. property
	local saved = joint:GetAttribute(attribute)
	local savedScale = joint:GetAttribute(attribute .. "Scale")
	if typeof(saved) ~= "CFrame" or typeof(savedScale) ~= "number" then
		saved = joint[property]
		savedScale = scale
		joint:SetAttribute(attribute, saved)
		joint:SetAttribute(attribute .. "Scale", scale)
	end
	if savedScale ~= scale then
		saved = CFrame.new(saved.Position * (scale / savedScale)) * saved.Rotation
	end
	return saved
end

local function getController(model: Model)
	local controller = controllers[model]
	if not controller then
		controller = { holds = {}, oneshot = nil, react = nil, offsets = nil }
		controllers[model] = controller
	end
	return controller
end

---------------------------------------------------------------------------
-- Sampling
---------------------------------------------------------------------------

-- Seconds into the one-shot, not counting hit-stop pauses
local function oneshotElapsed(oneshot, now: number): number
	if oneshot.frozenUntil and now < oneshot.frozenUntil then
		return oneshot.frozenAt
	end
	return now - oneshot.started - oneshot.paused
end

-- Weight of the melee hold pose (blends in at the start and out at the end)
local function holdWeight(oneshot, now: number): number
	if not oneshot or not oneshot.style.hold then
		return 0
	end
	local elapsed = oneshotElapsed(oneshot, now)
	local blendIn = math.clamp(elapsed / HOLD_BLEND_IN, 0, 1)
	local t = elapsed / oneshot.duration
	local blendOut = math.clamp((1 - t) / 0.2, 0, 1)
	return math.min(blendIn, blendOut)
end

local function reactOffsets(react, now: number)
	local elapsed = now - react.started
	if elapsed >= react.duration then
		return nil
	end
	-- Snap in fast, hold a moment, ease back
	local k
	if elapsed < 0.045 then
		k = elapsed / 0.045
	elseif elapsed < 0.09 then
		k = 1
	else
		local x = (elapsed - 0.09) / (react.duration - 0.09)
		k = 1 - x * x * (3 - 2 * x)
	end
	local angle = react.angle * k
	return {
		W = CFrame.fromAxisAngle(react.axis, angle),
		N = CFrame.fromAxisAngle(react.axis, angle * 0.6),
		R = CFrame.fromAxisAngle(react.axis, angle * -0.5),
		L = CFrame.fromAxisAngle(react.axis, angle * -0.5),
	}
end

local function update(model: Model, controller): boolean
	local joints = findJoints(model)
	local now = os.clock()
	local offsets = { R = ID, L = ID, W = ID, N = ID, G = ID }

	-- Held poses (blend in/out)
	for name, info in controller.holds do
		local pose = POSES[name]
		local weight
		if info.releasedAt then
			weight = 1 - math.clamp((now - info.releasedAt) / BLEND, 0, 1)
			if weight <= 0 then
				controller.holds[name] = nil
			end
		else
			weight = math.clamp((now - info.started) / BLEND, 0, 1)
		end
		if pose and weight > 0 then
			for field, offset in pose do
				offsets[field] = offsets[field] * ID:Lerp(offset, weight)
			end
		end
	end

	-- One-shot animation
	local oneshot = controller.oneshot
	if oneshot then
		local elapsed = oneshotElapsed(oneshot, now)
		local t = math.clamp(elapsed / oneshot.duration, 0, 1)
		if oneshot.style.custom then
			for field, offset in oneshot.style.custom(elapsed) do
				offsets[field] = offsets[field] * offset
			end
		else
			for _, field in FIELDS do
				offsets[field] = offsets[field] * SwingStyles.sampleField(oneshot.style.keys, t, field, oneshot.from)
			end
		end
		if t >= 1 then
			controller.oneshot = nil
		end
	end

	-- Hit reaction on top of everything
	local react = controller.react
	if react then
		local extra = reactOffsets(react, now)
		if extra then
			for field, offset in extra do
				offsets[field] = offset * offsets[field]
			end
		else
			controller.react = nil
		end
	end

	controller.offsets = offsets
	local scale = model:GetScale()
	for _, field in FIELDS do
		local joint = joints[field]
		if joint and joint.Parent then
			if field == "G" then
				-- Rotating the weapon by Q in its own frame means C1 = Q^-1 * C1
				joint.C1 = offsets.G:Inverse() * baseOf(joint, "C1", scale)
			elseif joint:IsA("AnimationConstraint") then
				-- Newer avatars joint with AnimationConstraints: Part1 sits at
				-- Attachment0 * Transform, so Attachment0 plays the role of C0
				local attachment = joint.Attachment0
				if attachment then
					attachment.CFrame = baseOf(attachment, "CFrame", scale) * offsets[field]
				end
			else
				joint.C0 = baseOf(joint, "C0", scale) * offsets[field]
			end
		end
	end

	return controller.oneshot ~= nil or next(controller.holds) ~= nil or controller.react ~= nil
end

RunService.RenderStepped:Connect(function()
	for model, controller in controllers do
		if not model.Parent then
			controllers[model] = nil
		else
			local ok, active = pcall(update, model, controller)
			if not ok then
				warn("[KAFU] animation error:", active)
				controllers[model] = nil
			elseif not active then
				-- Everything finished: joints are back at rest
				controller.offsets = nil
				controllers[model] = nil
			end
		end
	end
end)

-- Melee swings replace the default animation of the arms they use with the
-- fixed HOLD pose, after the Animator has written this frame's transforms.
RunService.PreSimulation:Connect(function()
	local now = os.clock()
	for model, controller in controllers do
		local oneshot = controller.oneshot
		local weight = holdWeight(oneshot, now)
		if weight > 0 and model.Parent then
			local jointsByName = oneshot.holdJoints
			if not jointsByName then
				jointsByName = {}
				for field in oneshot.style.fields do
					for _, name in CHAIN[field] or {} do
						local parent = model:FindFirstChild(JOINT_PARENTS[name])
						local joint = parent and parent:FindFirstChild(name)
						if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
							jointsByName[name] = joint
						end
					end
				end
				-- The weapon arm always holds the weapon the same way
				for _, name in CHAIN.R do
					local parent = model:FindFirstChild(JOINT_PARENTS[name])
					local joint = parent and parent:FindFirstChild(name)
					if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
						jointsByName[name] = joint
					end
				end
				oneshot.holdJoints = jointsByName
			end
			for name, joint in jointsByName do
				if joint.Parent then
					local goal = HOLD[name] or ID
					joint.Transform = if weight >= 1 then goal else joint.Transform:Lerp(goal, weight)
				end
			end
		end
	end
end)

---------------------------------------------------------------------------
-- Weapon trail (one per weapon, switched on during swings)
---------------------------------------------------------------------------

local trailTokens = setmetatable({}, { __mode = "k" })

function WeaponAnimator.trail(model: Model?, color: Color3?, duration: number, delay: number?)
	local tool = model and model:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	local a = handle and handle:FindFirstChild("TrailA")
	local b = handle and handle:FindFirstChild("TrailB")
	if not a or not b then
		return
	end
	local trail = handle:FindFirstChild("KafuTrail")
	if not trail then
		trail = Instance.new("Trail")
		trail.Name = "KafuTrail"
		trail.Attachment0 = a
		trail.Attachment1 = b
		trail.LightEmission = 1
		trail.Lifetime = 0.22
		trail.MinLength = 0.02
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, 0.4),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.WidthScale = NumberSequence.new(1, 0.3)
		trail.FaceCamera = false
		trail.Parent = handle
	end
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1), color or Color3.new(1, 1, 1))
	local token = {}
	trailTokens[trail] = token
	local function on()
		if trailTokens[trail] == token and trail.Parent then
			trail.Enabled = true
		end
	end
	if delay and delay > 0 then
		task.delay(delay, on)
	else
		on()
	end
	task.delay((delay or 0) + duration, function()
		if trailTokens[trail] == token and trail.Parent then
			trail.Enabled = false
		end
	end)
end

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------

-- Plays a one-shot style (a swing, throw, recoil...). duration overrides the style's length.
-- A new swing starts from the pose the previous one left (smooth combos).
function WeaponAnimator.play(model: Model?, styleName: string?, color: Color3?, duration: number?)
	if not model or not model.Parent then
		return
	end
	local style = STYLES[styleName or "SlashRight"]
	if not style then
		return
	end
	local controller = getController(model)
	local from = nil
	if controller.oneshot and controller.offsets and style.keys then
		from = controller.offsets
	end
	controller.oneshot = {
		style = style,
		name = styleName,
		started = os.clock(),
		paused = 0,
		duration = duration or style.duration,
		from = from,
	}
	if style.keys and not NO_TRAIL[styleName] then
		local length = duration or style.duration
		if style.active then
			-- Light the trail only around the strike
			local from_, to = style.active[1], style.active[2]
			WeaponAnimator.trail(model, color, (to - from_) * length + 0.08, math.max(0, from_ * length - 0.04))
		else
			WeaponAnimator.trail(model, color, length * 0.75)
		end
	end
end

-- Freezes the current swing for a moment (hit-stop on impact).
function WeaponAnimator.hitStop(model: Model?, duration: number)
	local controller = model and controllers[model]
	local oneshot = controller and controller.oneshot
	if not oneshot or oneshot.frozenUntil then
		return
	end
	local now = os.clock()
	oneshot.frozenAt = oneshotElapsed(oneshot, now)
	oneshot.frozenUntil = now + duration
	oneshot.paused += duration
end

-- Seconds since the current swing started (pauses excluded), or nil.
function WeaponAnimator.swingTime(model: Model?): (number?, string?)
	local controller = model and controllers[model]
	local oneshot = controller and controller.oneshot
	if not oneshot then
		return nil
	end
	return oneshotElapsed(oneshot, os.clock()), oneshot.name
end

-- A short flinch away from a hit. fromPos = where the hit came from.
function WeaponAnimator.flinch(model: Model?, fromPos: Vector3, strength: number?)
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local away = root.Position - fromPos
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.01 then
		away = -root.CFrame.LookVector
	end
	-- Lean the chest away from the hit: rotate "up" toward the push direction
	local localAway = root.CFrame:VectorToObjectSpace(away.Unit)
	local axis = Vector3.yAxis:Cross(localAway)
	if axis.Magnitude < 0.01 then
		return
	end
	local controller = getController(model)
	controller.react = {
		started = os.clock(),
		duration = 0.32,
		axis = axis.Unit,
		angle = math.rad(16 * (strength or 1)),
	}
end

-- Starts or stops a held pose (shield up, scope, channel).
function WeaponAnimator.hold(model: Model?, poseName: string, on: boolean)
	if not model or not POSES[poseName] then
		return
	end
	local controller = getController(model)
	if on then
		controller.holds[poseName] = { started = os.clock() }
	elseif controller.holds[poseName] then
		controller.holds[poseName].releasedAt = os.clock()
	end
end

function WeaponAnimator.spin(model: Model?, duration: number, color: Color3?)
	WeaponAnimator.play(model, "Spin", color, duration)
	-- Keep the trail glowing while spinning
	task.spawn(function()
		local started = os.clock()
		while os.clock() - started < duration and model and model.Parent do
			WeaponAnimator.trail(model, color, 0.35)
			task.wait(0.3)
		end
	end)
end

function WeaponAnimator.has(styleName: string): boolean
	return STYLES[styleName] ~= nil or POSES[styleName] ~= nil
end

WeaponAnimator.Styles = STYLES
WeaponAnimator.Poses = POSES

return WeaponAnimator
