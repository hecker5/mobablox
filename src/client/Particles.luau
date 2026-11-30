-- Particle helpers: one-shot bursts at a position, and emitters attached to a part.

local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Particles = {}

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

local function range(a, b)
	return NumberRange.new(a, b)
end

local PRESETS = {
	Sparks = {
		texture = SPARKLE,
		count = 14,
		speed = range(14, 26),
		lifetime = range(0.15, 0.35),
		size = NumberSequence.new(0.45, 0),
		light = 1,
		drag = 5,
		spread = 180,
	},
	Smoke = {
		texture = SMOKE,
		count = 10,
		speed = range(2, 6),
		lifetime = range(0.9, 1.5),
		size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 5) }),
		transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) }),
		fixedColor = Color3.fromRGB(90, 80, 75),
		spread = 180,
		rotSpeed = range(-60, 60),
	},
	Fire = {
		texture = FIRE,
		count = 18,
		speed = range(8, 18),
		lifetime = range(0.25, 0.55),
		size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 0.4) }),
		light = 1,
		drag = 3,
		spread = 180,
		fixedColor = Color3.fromRGB(255, 150, 60),
	},
	Stars = {
		texture = SPARKLE,
		count = 14,
		speed = range(5, 12),
		lifetime = range(0.5, 0.9),
		size = NumberSequence.new(0.6, 0),
		light = 1,
		drag = 2,
		spread = 180,
	},
	Dust = {
		texture = SMOKE,
		count = 22,
		speed = range(10, 20),
		lifetime = range(0.6, 1.1),
		size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 4) }),
		transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		fixedColor = Color3.fromRGB(205, 175, 130),
		drag = 4,
		spread = 90,
		direction = Enum.NormalId.Top,
	},
	Embers = {
		texture = SPARKLE,
		count = 10,
		speed = range(2, 6),
		lifetime = range(0.8, 1.5),
		size = NumberSequence.new(0.3, 0),
		light = 1,
		acceleration = Vector3.new(0, 6, 0),
		spread = 60,
		direction = Enum.NormalId.Top,
	},
	Heal = {
		texture = SPARKLE,
		count = 8,
		speed = range(2, 4),
		lifetime = range(0.6, 1),
		size = NumberSequence.new(0.5, 0),
		light = 1,
		acceleration = Vector3.new(0, 5, 0),
		spread = 180,
		fixedColor = Color3.fromRGB(110, 255, 140),
	},
	Dark = {
		texture = SMOKE,
		count = 12,
		speed = range(3, 8),
		lifetime = range(0.5, 0.9),
		size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 3) }),
		transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		spread = 180,
		rotSpeed = range(-90, 90),
	},
}

local function configure(emitter: ParticleEmitter, preset, color: Color3?)
	emitter.Texture = preset.texture
	emitter.Speed = preset.speed
	emitter.Lifetime = preset.lifetime
	emitter.Size = preset.size
	emitter.Transparency = preset.transparency or NumberSequence.new(0, 1)
	emitter.LightEmission = preset.light or 0
	emitter.Drag = preset.drag or 0
	emitter.Acceleration = preset.acceleration or Vector3.zero
	emitter.SpreadAngle = Vector2.new(preset.spread or 180, preset.spread or 180)
	emitter.EmissionDirection = preset.direction or Enum.NormalId.Top
	emitter.RotSpeed = preset.rotSpeed or NumberRange.new(0)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Color = ColorSequence.new(preset.fixedColor or color or Color3.new(1, 1, 1))
end

-- One-shot burst of particles at a world position.
function Particles.burst(position: Vector3, presetName: string, color: Color3?, scale: number?)
	local preset = PRESETS[presetName]
	if not preset then
		return
	end
	local holder = Instance.new("Attachment")
	holder.Position = position
	holder.Parent = Workspace.Terrain
	local emitter = Instance.new("ParticleEmitter")
	configure(emitter, preset, color)
	emitter.Enabled = false
	emitter.Parent = holder
	emitter:Emit(math.max(1, math.floor(preset.count * (scale or 1))))
	Debris:AddItem(holder, preset.lifetime.Max + 0.3)
end

-- Continuous emitter on a part for a while (e.g. embers under a gliding hero).
function Particles.attach(part: BasePart, presetName: string, color: Color3?, duration: number, rate: number?)
	local preset = PRESETS[presetName]
	if not preset or not part then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	configure(emitter, preset, color)
	emitter.Rate = rate or 20
	emitter.Parent = part
	task.delay(duration, function()
		emitter.Enabled = false
		Debris:AddItem(emitter, preset.lifetime.Max + 0.2)
	end)
	return emitter
end

return Particles
