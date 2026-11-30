-- Procedural weapon swings: rotates the right shoulder (and waist) joints for a
-- moment so swords swing and spears thrust. Every client animates every
-- character locally, so this costs nothing on the network.
--
-- How it works: a Motor6D places Part1 at Part0 * C0 * Transform. Roblox's
-- animations write Transform; we only offset C0 for a short time and then put
-- it back.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local WeaponAnimator = {}

local rad = math.rad
local ID = CFrame.identity

-- Keyframes: t goes 0 -> 1 over the duration.
-- shoulder / waist are offsets applied to the joint's C0. tilt rotates the
-- weapon in the hand (so an upright blade can point forward for a stab).
local STYLES = {
	SlashRight = {
		duration = 0.3,
		keys = {
			{ t = 0, shoulder = CFrame.Angles(rad(15), rad(-75), 0), waist = CFrame.Angles(0, rad(-20), 0) },
			{ t = 0.45, shoulder = CFrame.Angles(rad(-10), rad(85), 0), waist = CFrame.Angles(0, rad(25), 0) },
			{ t = 1, shoulder = ID, waist = ID },
		},
	},
	SlashLeft = {
		duration = 0.3,
		keys = {
			{ t = 0, shoulder = CFrame.Angles(rad(15), rad(85), 0), waist = CFrame.Angles(0, rad(25), 0) },
			{ t = 0.45, shoulder = CFrame.Angles(rad(-10), rad(-75), 0), waist = CFrame.Angles(0, rad(-20), 0) },
			{ t = 1, shoulder = ID, waist = ID },
		},
	},
	Overhead = {
		duration = 0.5,
		keys = {
			{ t = 0, shoulder = CFrame.Angles(rad(110), 0, 0), waist = CFrame.Angles(rad(8), 0, 0) },
			{ t = 0.25, shoulder = CFrame.Angles(rad(120), 0, 0), waist = CFrame.Angles(rad(10), 0, 0) },
			{ t = 0.55, shoulder = CFrame.Angles(rad(-55), 0, 0), waist = CFrame.Angles(rad(-15), 0, 0) },
			{ t = 1, shoulder = ID, waist = ID },
		},
	},
	Thrust = {
		duration = 0.32,
		keys = {
			{ t = 0, shoulder = CFrame.new(0, 0, 0.9) },
			{ t = 0.35, shoulder = CFrame.new(0, 0, -1.8), waist = CFrame.Angles(0, rad(-12), 0) },
			{ t = 1, shoulder = ID, waist = ID },
		},
	},
	Stab = {
		duration = 0.32,
		keys = {
			{ t = 0, shoulder = CFrame.new(0, 0, 0.9), tilt = CFrame.Angles(rad(-90), 0, 0) },
			{ t = 0.35, shoulder = CFrame.new(0, 0, -1.8), waist = CFrame.Angles(0, rad(-12), 0), tilt = CFrame.Angles(rad(-90), 0, 0) },
			{ t = 0.8, shoulder = ID, waist = ID, tilt = CFrame.Angles(rad(-90), 0, 0) },
			{ t = 1, shoulder = ID, waist = ID, tilt = ID },
		},
	},
	Sweep = {
		duration = 0.42,
		keys = {
			{ t = 0, shoulder = CFrame.Angles(rad(20), rad(-100), 0), waist = CFrame.Angles(0, rad(-35), 0) },
			{ t = 0.5, shoulder = CFrame.Angles(rad(-5), rad(105), 0), waist = CFrame.Angles(0, rad(40), 0) },
			{ t = 1, shoulder = ID, waist = ID },
		},
	},
	Bash = {
		duration = 0.45,
		keys = {
			{ t = 0, shoulder = CFrame.new(0, 0, -0.8), waist = CFrame.Angles(rad(-10), 0, 0) },
			{ t = 0.7, shoulder = CFrame.new(0, 0, -0.8), waist = CFrame.Angles(rad(-10), 0, 0) },
			{ t = 1, shoulder = ID, waist = ID },
		},
	},
}

local originals = setmetatable({}, { __mode = "k" }) -- [joint] = original C0 or C1
local playing = setmetatable({}, { __mode = "k" }) -- [model] = token

local function remember(joint, property)
	local key = joint
	local store = originals[key]
	if not store then
		store = {}
		originals[key] = store
	end
	if store[property] == nil then
		store[property] = joint[property]
	end
	return store[property]
end

local function shoulderOf(model: Model)
	local arm = model:FindFirstChild("RightUpperArm")
	local joint = arm and arm:FindFirstChild("RightShoulder")
	if not joint then
		local torso = model:FindFirstChild("Torso")
		joint = torso and torso:FindFirstChild("Right Shoulder")
	end
	return joint
end

local function waistOf(model: Model)
	local upper = model:FindFirstChild("UpperTorso")
	return upper and upper:FindFirstChild("Waist")
end

local function gripOf(model: Model)
	local hand = model:FindFirstChild("RightHand") or model:FindFirstChild("Right Arm")
	return hand and hand:FindFirstChild("RightGrip")
end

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

local function restore(model: Model)
	local shoulder = shoulderOf(model)
	if shoulder and originals[shoulder] and originals[shoulder].C0 then
		shoulder.C0 = originals[shoulder].C0
	end
	local waist = waistOf(model)
	if waist and originals[waist] and originals[waist].C0 then
		waist.C0 = originals[waist].C0
	end
	local grip = gripOf(model)
	if grip and originals[grip] and originals[grip].C1 then
		grip.C1 = originals[grip].C1
	end
end

local function weaponTrail(model: Model, color: Color3?, duration: number)
	local tool = model:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	local a = handle and handle:FindFirstChild("TrailA")
	local b = handle and handle:FindFirstChild("TrailB")
	if not a or not b then
		return
	end
	local trail = Instance.new("Trail")
	trail.Attachment0 = a
	trail.Attachment1 = b
	trail.Color = ColorSequence.new(color or Color3.new(1, 1, 1))
	trail.LightEmission = 1
	trail.Lifetime = 0.16
	trail.MinLength = 0.05
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	trail.FaceCamera = false
	trail.Parent = handle
	task.delay(duration, function()
		trail.Enabled = false
	end)
	Debris:AddItem(trail, duration + 0.4)
end

-- Plays a swing style on a character.
function WeaponAnimator.play(model: Model?, styleName: string?, color: Color3?, speed: number?)
	if not model or not model.Parent then
		return
	end
	local style = STYLES[styleName or "SlashRight"] or STYLES.SlashRight
	local shoulder = shoulderOf(model)
	if not shoulder then
		return
	end
	local waist = waistOf(model)
	local grip = gripOf(model)

	restore(model)
	local shoulderBase = remember(shoulder, "C0")
	local waistBase = if waist then remember(waist, "C0") else nil
	local gripBase = if grip then remember(grip, "C1") else nil

	local token = {}
	playing[model] = token
	local duration = style.duration / (speed or 1)
	weaponTrail(model, color, duration * 0.7)

	local started = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		if playing[model] ~= token or not shoulder.Parent then
			connection:Disconnect()
			return
		end
		local t = math.clamp((os.clock() - started) / duration, 0, 1)
		shoulder.C0 = shoulderBase * sample(style.keys, t, "shoulder")
		if waist and waistBase then
			waist.C0 = waistBase * sample(style.keys, t, "waist")
		end
		if grip and gripBase and grip.Parent then
			-- Rotating the weapon by Q in its own frame means C1 = Q^-1 * C1
			grip.C1 = sample(style.keys, t, "tilt"):Inverse() * gripBase
		end
		if t >= 1 then
			connection:Disconnect()
			if playing[model] == token then
				playing[model] = nil
				restore(model)
			end
		end
	end)
end

-- Spins the upper body for a while (Hassad's ultimate).
function WeaponAnimator.spin(model: Model?, duration: number, color: Color3?)
	if not model then
		return
	end
	local waist = waistOf(model)
	if not waist then
		return
	end
	restore(model)
	local base = remember(waist, "C0")
	local token = {}
	playing[model] = token
	local started = os.clock()
	local lastTrail = 0
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - started
		if playing[model] ~= token or not waist.Parent or elapsed >= duration then
			connection:Disconnect()
			if playing[model] == token then
				playing[model] = nil
				restore(model)
			end
			return
		end
		waist.C0 = base * CFrame.Angles(0, elapsed * 18, 0)
		if elapsed - lastTrail > 0.3 then
			lastTrail = elapsed
			weaponTrail(model, color, 0.3)
		end
	end)
end

WeaponAnimator.Styles = STYLES

return WeaponAnimator
