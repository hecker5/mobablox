-- Procedural animations for weapons and abilities.
--
-- A Motor6D places Part1 at Part0 * C0 * Transform. Roblox's own animations
-- write Transform; we offset C0 (and the weapon grip's C1) for a moment and
-- then put it back. Newer avatars use AnimationConstraints instead of Motor6Ds;
-- for those we offset the joint's Attachment0, which plays the part of C0. Every client animates every character locally, so this
-- costs nothing on the network.
--
-- Joints:  R = right shoulder, L = left shoulder, W = waist, N = neck,
--          G = weapon in the hand (rotation of the grip)
-- Layers:  "holds" are poses kept while a key is held (shield up, scope);
--          one "one-shot" animation plays on top (a swing, a throw...).
-- The original C0/C1 of each joint is stored as an attribute on the joint,
-- so it can never get lost or drift.

local RunService = game:GetService("RunService")

local WeaponAnimator = {}

local rad = math.rad
local ID = CFrame.identity
local A = CFrame.Angles
local function T(x, y, z)
	return CFrame.new(x, y, z)
end

local FIELDS = { "R", "L", "W", "N", "G" }
local BLEND = 0.12

-- One-shot animations. Each key: t (0..1) and offsets for any of R/L/W/N/G.
local STYLES = {
	SlashRight = {
		duration = 0.3,
		keys = {
			{ t = 0, R = A(rad(15), rad(-80), 0), W = A(0, rad(-25), 0) },
			{ t = 0.45, R = A(rad(-10), rad(90), 0), W = A(0, rad(30), 0) },
			{ t = 1 },
		},
	},
	SlashLeft = {
		duration = 0.3,
		keys = {
			{ t = 0, R = A(rad(15), rad(90), 0), W = A(0, rad(30), 0) },
			{ t = 0.45, R = A(rad(-10), rad(-80), 0), W = A(0, rad(-25), 0) },
			{ t = 1 },
		},
	},
	Overhead = {
		duration = 0.5,
		keys = {
			{ t = 0, R = A(rad(110), 0, 0), L = A(rad(60), 0, 0), W = A(rad(10), 0, 0) },
			{ t = 0.25, R = A(rad(125), 0, 0), L = A(rad(70), 0, 0), W = A(rad(12), 0, 0) },
			{ t = 0.55, R = A(rad(-55), 0, 0), L = A(rad(20), 0, 0), W = A(rad(-18), 0, 0) },
			{ t = 1 },
		},
	},
	Thrust = {
		duration = 0.32,
		keys = {
			{ t = 0, R = T(0, 0, 0.9), W = A(0, rad(10), 0) },
			{ t = 0.35, R = T(0, 0, -1.8), W = A(rad(-8), rad(-14), 0) },
			{ t = 1 },
		},
	},
	Stab = {
		duration = 0.34,
		keys = {
			{ t = 0, R = T(0, 0, 0.9), G = A(rad(-90), 0, 0) },
			{ t = 0.35, R = T(0, 0, -1.9), W = A(rad(-10), rad(-14), 0), G = A(rad(-90), 0, 0) },
			{ t = 0.8, G = A(rad(-90), 0, 0) },
			{ t = 1 },
		},
	},
	Sweep = {
		duration = 0.42,
		keys = {
			{ t = 0, R = A(rad(25), rad(-105), 0), W = A(0, rad(-40), 0) },
			{ t = 0.5, R = A(rad(-5), rad(110), 0), W = A(0, rad(45), 0) },
			{ t = 1 },
		},
	},
	Bash = {
		duration = 0.45,
		keys = {
			{ t = 0, R = T(0, 0, -0.8), L = A(rad(90), rad(-30), 0), W = A(rad(-12), 0, 0) },
			{ t = 0.7, R = T(0, 0, -0.8), L = A(rad(90), rad(-30), 0), W = A(rad(-12), 0, 0) },
			{ t = 1 },
		},
	},
	Throw = {
		duration = 0.45,
		keys = {
			{ t = 0, R = A(rad(130), 0, 0), L = A(rad(60), 0, 0), W = A(rad(8), rad(-25), 0) },
			{ t = 0.35, R = A(rad(-40), 0, 0), L = A(rad(-20), 0, 0), W = A(rad(-14), rad(25), 0) },
			{ t = 1 },
		},
	},
	Block = {
		duration = 0.8,
		keys = {
			{ t = 0, R = A(rad(35), rad(70), 0), W = A(rad(5), 0, 0), G = A(0, 0, rad(90)) },
			{ t = 0.8, R = A(rad(35), rad(70), 0), W = A(rad(5), 0, 0), G = A(0, 0, rad(90)) },
			{ t = 1 },
		},
	},
	Point = {
		duration = 0.6,
		keys = {
			{ t = 0, L = A(rad(40), 0, 0) },
			{ t = 0.25, L = A(rad(100), rad(-10), 0) },
			{ t = 0.75, L = A(rad(100), rad(-10), 0) },
			{ t = 1 },
		},
	},
	Raise = {
		duration = 0.65,
		keys = {
			{ t = 0, L = A(rad(60), 0, 0), R = A(rad(20), 0, 0) },
			{ t = 0.3, L = A(rad(170), 0, rad(-10)), R = A(rad(75), 0, 0), W = A(rad(10), 0, 0) },
			{ t = 0.75, L = A(rad(170), 0, rad(-10)), R = A(rad(75), 0, 0), W = A(rad(10), 0, 0) },
			{ t = 1 },
		},
	},
	Slam = {
		duration = 0.55,
		keys = {
			{ t = 0, R = A(rad(115), 0, 0), L = A(rad(170), 0, 0), W = A(rad(12), 0, 0) },
			{ t = 0.4, R = A(rad(-60), 0, 0), L = A(rad(40), 0, 0), W = A(rad(-28), 0, 0) },
			{ t = 0.7, R = A(rad(-60), 0, 0), L = A(rad(40), 0, 0), W = A(rad(-28), 0, 0) },
			{ t = 1 },
		},
	},
	Recoil = {
		duration = 0.1,
		keys = {
			{ t = 0, R = T(0, 0, 0.35) * A(rad(10), 0, 0) },
			{ t = 1 },
		},
	},
	BigRecoil = {
		duration = 0.35,
		keys = {
			{ t = 0, R = T(0, 0, 0.7) * A(rad(32), 0, 0), W = A(rad(10), 0, 0), N = A(rad(8), 0, 0) },
			{ t = 1 },
		},
	},
	Place = {
		duration = 0.6,
		keys = {
			{ t = 0 },
			{ t = 0.35, W = A(rad(-35), 0, 0), L = A(rad(55), 0, 0) },
			{ t = 0.7, W = A(rad(-35), 0, 0), L = A(rad(55), 0, 0) },
			{ t = 1 },
		},
	},
	Cast = {
		duration = 0.4,
		keys = {
			{ t = 0, L = A(rad(40), 0, 0), R = A(rad(10), 0, 0) },
			{ t = 0.3, L = T(0, 0, -0.6) * A(rad(95), rad(-20), 0), R = A(rad(25), 0, 0), W = A(rad(-6), 0, 0) },
			{ t = 1 },
		},
	},
	Lean = {
		duration = 0.35,
		keys = {
			{ t = 0, W = A(rad(-28), 0, 0), L = A(rad(-35), 0, 0), R = A(rad(-20), 0, 0) },
			{ t = 0.7, W = A(rad(-28), 0, 0), L = A(rad(-35), 0, 0), R = A(rad(-20), 0, 0) },
			{ t = 1 },
		},
	},
	Slide = {
		duration = 0.45,
		keys = {
			{ t = 0, W = A(rad(22), 0, 0), L = A(rad(30), 0, rad(-30)) },
			{ t = 0.75, W = A(rad(22), 0, 0), L = A(rad(30), 0, rad(-30)) },
			{ t = 1 },
		},
	},
	PunchRight = {
		duration = 0.26,
		keys = {
			{ t = 0, R = T(0, 0, 0.8) * A(rad(10), rad(-15), 0), W = A(0, rad(18), 0) },
			{ t = 0.35, R = T(0, 0, -1.6) * A(rad(-5), rad(10), 0), W = A(rad(-6), rad(-22), 0) },
			{ t = 1 },
		},
	},
	PunchLeft = {
		duration = 0.26,
		keys = {
			{ t = 0, L = A(rad(80), 0, 0) * T(0, 0, 0.8), W = A(0, rad(-18), 0) },
			{ t = 0.35, L = A(rad(95), rad(-15), 0) * T(0, -1.4, 0), W = A(rad(-6), rad(22), 0) },
			{ t = 1 },
		},
	},
	Roar = {
		duration = 0.9,
		keys = {
			{ t = 0, W = A(rad(10), 0, 0) },
			{ t = 0.2, W = A(rad(-18), 0, 0), N = A(rad(18), 0, 0), L = A(rad(70), 0, rad(-60)), R = A(rad(30), 0, rad(50)) },
			{ t = 0.8, W = A(rad(-18), 0, 0), N = A(rad(18), 0, 0), L = A(rad(70), 0, rad(-60)), R = A(rad(30), 0, rad(50)) },
			{ t = 1 },
		},
	},
	Release = {
		duration = 0.35,
		keys = {
			{ t = 0, L = A(rad(90), rad(-35), 0) * T(0, 0.8, 0), R = A(rad(10), 0, 0) },
			{ t = 0.25, L = A(rad(90), rad(-40), rad(20)) * T(0, 1.2, 0), R = A(rad(14), 0, 0) },
			{ t = 1 },
		},
	},
	StaffRaise = {
		duration = 0.7,
		keys = {
			{ t = 0, R = A(rad(20), 0, 0) },
			{ t = 0.3, R = A(rad(150), 0, 0), L = A(rad(150), 0, rad(-15)), W = A(rad(12), 0, 0), N = A(rad(15), 0, 0) },
			{ t = 0.75, R = A(rad(150), 0, 0), L = A(rad(150), 0, rad(-15)), W = A(rad(12), 0, 0), N = A(rad(15), 0, 0) },
			{ t = 1 },
		},
	},
	Rage = {
		duration = 1,
		keys = {
			{ t = 0, R = A(rad(60), rad(60), 0), L = A(rad(60), rad(-60), 0), W = A(rad(-10), 0, 0) },
			{ t = 0.25, R = A(rad(40), rad(80), 0), L = A(rad(40), rad(-80), 0), W = A(rad(15), 0, 0), N = A(rad(25), 0, 0) },
			{ t = 0.5, R = A(rad(130), 0, rad(30)), L = A(rad(150), 0, rad(-30)), W = A(rad(20), 0, 0), N = A(rad(30), 0, 0) },
			{ t = 0.85, R = A(rad(130), 0, rad(30)), L = A(rad(150), 0, rad(-30)), W = A(rad(20), 0, 0), N = A(rad(30), 0, 0) },
			{ t = 1 },
		},
	},
	-- Spinning upper body (Hassad's ultimate); duration comes from the caller
	Spin = {
		duration = 3,
		custom = function(elapsed)
			return { W = A(0, elapsed * 18, 0), R = A(0, rad(-45), 0) }
		end,
	},
}

-- Poses held while a key is held
local POSES = {
	Brace = { L = A(rad(90), rad(-35), 0), R = A(0, rad(20), 0), W = A(rad(-6), 0, 0) },
	Aim = { R = A(rad(8), 0, 0), L = A(rad(90), rad(-40), 0), N = A(rad(-4), 0, 0) },
	Channel = { R = A(rad(25), 0, 0), L = A(rad(70), rad(-25), 0) },
	DrawBow = { L = A(rad(90), rad(-40), 0) * T(0, 1.2, 0), R = A(rad(12), 0, 0), N = A(0, rad(-10), 0) },
}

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
		controller = { holds = {}, oneshot = nil }
		controllers[model] = controller
	end
	return controller
end

---------------------------------------------------------------------------
-- Sampling
---------------------------------------------------------------------------

local function easeOut(x: number): number
	return 1 - (1 - x) * (1 - x)
end

local function sample(keys, t: number, field: string): CFrame
	local previous = keys[1]
	for i = 2, #keys do
		local key = keys[i]
		if t <= key.t then
			local a = previous[field] or ID
			local b = key[field] or ID
			local span = key.t - previous.t
			local alpha = if span > 0 then easeOut((t - previous.t) / span) else 1
			return a:Lerp(b, alpha)
		end
		previous = key
	end
	return keys[#keys][field] or ID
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
		local elapsed = now - oneshot.started
		local t = math.clamp(elapsed / oneshot.duration, 0, 1)
		if oneshot.style.custom then
			for field, offset in oneshot.style.custom(elapsed) do
				offsets[field] = offsets[field] * offset
			end
		else
			for _, field in FIELDS do
				offsets[field] = offsets[field] * sample(oneshot.style.keys, t, field)
			end
		end
		if t >= 1 then
			controller.oneshot = nil
		end
	end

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

	return controller.oneshot ~= nil or next(controller.holds) ~= nil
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
				controllers[model] = nil
			end
		end
	end
end)

---------------------------------------------------------------------------
-- Weapon trail (one per weapon, switched on during swings)
---------------------------------------------------------------------------

local trailTokens = setmetatable({}, { __mode = "k" })

function WeaponAnimator.trail(model: Model?, color: Color3?, duration: number)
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
	trail.Enabled = true
	local token = {}
	trailTokens[trail] = token
	task.delay(duration, function()
		if trailTokens[trail] == token and trail.Parent then
			trail.Enabled = false
		end
	end)
end

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------

-- Plays a one-shot style (a swing, throw, recoil...). duration overrides the style's length.
function WeaponAnimator.play(model: Model?, styleName: string?, color: Color3?, duration: number?)
	if not model or not model.Parent then
		return
	end
	local style = STYLES[styleName or "SlashRight"]
	if not style then
		return
	end
	local controller = getController(model)
	controller.oneshot = {
		style = style,
		started = os.clock(),
		duration = duration or style.duration,
	}
	if style.keys and not NO_TRAIL[styleName] then
		WeaponAnimator.trail(model, color, (duration or style.duration) * 0.75)
	end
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
