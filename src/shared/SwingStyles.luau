-- Procedural animation data shared by the client (WeaponAnimator plays it)
-- and the server (MeleeSweep rebuilds where the weapon is during a swing).
--
-- Joints:  R = right shoulder, L = left shoulder, W = waist, N = neck,
--          G = weapon in the hand (rotation of the grip)
-- A style is a list of keys: t (0..1 of the duration), an optional ease for the
-- segment that ends at this key ("out" default, "in", "inout", "linear"), and
-- offsets for any of R/L/W/N/G.
--
-- Melee styles also have:
--   active = { from, to }  the part of the swing that can hit (0..1)
--   limb = "Left"          the strike is the left fist (default: the weapon)
--   hold = true            while playing, the arms use the fixed HOLD pose below
--                          instead of the default animations, so the swing looks
--                          the same while running and the server knows exactly
--                          where the weapon is.

local SwingStyles = {}

local rad = math.rad
local ID = CFrame.identity
local A = CFrame.Angles
local function T(x, y, z)
	return CFrame.new(x, y, z)
end
-- Arm offset in degrees: roll around the arm, then raise (pitch), then turn (yaw).
-- At rest the hand holds the weapon in front (the "tool" pose), so:
--   pitch > 0 raises the arm, pitch < 0 lowers it,
--   yaw > 0 swings it to the left, yaw < 0 to the right.
local function P(pitch: number, yaw: number, roll: number?)
	return A(0, rad(yaw), 0) * A(rad(pitch), 0, 0) * A(0, 0, rad(roll or 0))
end
-- Waist / neck in degrees: pitch > 0 leans back, yaw > 0 turns the chest to the left.
local function B(pitch: number, yaw: number, roll: number?)
	return A(0, rad(yaw), 0) * A(rad(pitch), 0, rad(roll or 0))
end
-- Left arm without a held weapon (it hangs at rest): raise forward, then turn.
local function LA(pitch: number, yaw: number)
	return A(0, rad(yaw), 0) * A(rad(pitch), 0, 0)
end
-- Weapon in the hand: pitch < 0 tips the blade from "up" toward the line of the arm.
local function G(pitch: number)
	return A(rad(pitch), 0, 0)
end

SwingStyles.FIELDS = { "R", "L", "W", "N", "G" }

-- The default R15 "tool held" pose (Animate's toolnone) as joint transforms.
-- Melee swings force these while they play (see hold above).
SwingStyles.HOLD = {
	RightShoulder = A(rad(79), 0, 0),
	RightElbow = A(rad(13), 0, 0),
	RightWrist = ID,
	LeftShoulder = ID,
	LeftElbow = ID,
	LeftWrist = ID,
	Waist = ID,
	Neck = ID,
}
-- Which joints each field moves (and which joints the hold pose covers)
SwingStyles.CHAIN = {
	R = { "RightShoulder", "RightElbow", "RightWrist" },
	L = { "LeftShoulder", "LeftElbow", "LeftWrist" },
	W = { "Waist" },
	N = { "Neck" },
}

---------------------------------------------------------------------------
-- Styles
---------------------------------------------------------------------------

local STYLES = {
	-------------------------------------------------------------------------
	-- Melee primaries: wind-up -> strike -> follow-through -> recover
	-------------------------------------------------------------------------

	-- Tuwaiq: spear pulled back beside the shield, then driven straight forward
	-- along the crosshair line (the whole spear hits: hitFromGrip)
	SpearThrust = {
		duration = 0.46,
		hold = true,
		active = { 0.3, 0.6 },
		keys = {
			{ t = 0 },
			{ t = 0.3, ease = "inout", R = T(0, 0.1, 1.4) * P(-6, 2), L = P(55, -30), W = B(2, -22), N = B(0, 14) },
			{ t = 0.44, ease = "linear", R = T(0, 0, -2.4) * P(-5, -2), L = P(45, -15), W = B(-6, 6), N = B(0, -6) },
			{ t = 0.6, R = T(0, 0, -2.6) * P(-5, -2), L = P(40, -10), W = B(-8, 8), N = B(0, -8) },
			{ t = 1, ease = "inout" },
		},
	},

	-- Sarim: the great sword raised high on the right, cleaved diagonally down to the low left
	GreatCleave = {
		duration = 0.62,
		hold = true,
		active = { 0.32, 0.56 },
		keys = {
			{ t = 0 },
			{ t = 0.3, ease = "inout", R = P(60, -85, -30), L = P(80, -30), W = B(6, -26), N = B(0, 12), G = G(-45) },
			{ t = 0.48, ease = "linear", R = P(-35, 38, -30), L = P(10, 25), W = B(-12, 24), N = B(-6, -10), G = G(-45) },
			{ t = 0.62, R = P(-48, 50, -30), L = P(0, 30), W = B(-16, 30), N = B(-8, -12), G = G(-45) },
			{ t = 1, ease = "inout" },
		},
	},

	-- Dirgham: hammer lifted high behind the head with both hands, then slammed down in front
	HammerSlam = {
		duration = 0.66,
		hold = true,
		active = { 0.36, 0.58 },
		keys = {
			{ t = 0 },
			{ t = 0.34, ease = "inout", R = P(150, -10), L = P(150, 8), W = B(16, -8), N = B(-10, 0), G = G(-70) },
			{ t = 0.5, ease = "in", R = P(-30, 4), L = P(-15, 14), W = B(-24, 6), N = B(10, 0), G = G(-70) },
			{ t = 0.66, R = P(-38, 4), L = P(-22, 14), W = B(-28, 6), N = B(12, 0), G = G(-70) },
			{ t = 1, ease = "inout" },
		},
	},

	-- Sakhr: right straight with the stone fist (the tool); the chest turns into it
	StoneJabRight = {
		duration = 0.36,
		hold = true,
		active = { 0.28, 0.58 },
		keys = {
			{ t = 0 },
			{ t = 0.26, ease = "inout", R = T(0, -0.1, 1.2) * P(-6, -6), L = P(60, -40), W = B(0, -22), N = B(0, 10) },
			{ t = 0.42, ease = "linear", R = T(0, 0, -2.4) * P(-6, -2), L = P(40, -30), W = B(-8, 12), N = B(0, -6) },
			{ t = 0.58, R = T(0, 0, -2.6) * P(-6, -2), L = P(40, -30), W = B(-10, 16), N = B(0, -8) },
			{ t = 1, ease = "inout" },
		},
	},

	-- Sakhr: left straight with the stone fist (the model's left hand)
	StoneJabLeft = {
		duration = 0.36,
		hold = true,
		limb = "Left",
		active = { 0.28, 0.58 },
		keys = {
			{ t = 0 },
			{ t = 0.26, ease = "inout", L = T(0, 0.2, 1) * LA(75, 10), R = P(-10, -10), W = B(0, 22), N = B(0, -10) },
			{ t = 0.42, ease = "linear", L = T(0, 0, -2.2) * LA(92, -14), R = P(-15, -20), W = B(-8, -20), N = B(0, 8) },
			{ t = 0.58, L = T(0, 0, -2.4) * LA(92, -16), R = P(-15, -20), W = B(-10, -24), N = B(0, 10) },
			{ t = 1, ease = "inout" },
		},
	},

	-- Sakhr: the third punch, a rising right hook that drives through the target
	StoneHook = {
		duration = 0.44,
		hold = true,
		active = { 0.32, 0.6 },
		keys = {
			{ t = 0 },
			{ t = 0.3, ease = "inout", R = T(0, -0.4, 0.9) * P(-30, -12), L = P(60, -40), W = B(4, -28), N = B(0, 12) },
			{ t = 0.46, ease = "linear", R = T(0, 0.3, -1.9) * P(32, -2), L = P(40, -30), W = B(-14, 16), N = B(-4, -8) },
			{ t = 0.6, R = T(0, 0.4, -2.1) * P(42, -2), L = P(40, -30), W = B(-16, 20), N = B(-6, -10) },
			{ t = 1, ease = "inout" },
		},
	},

	-- Sarim (sword): the blade dragged low on the left, then cut up and across to the high right
	RisingCut = {
		duration = 0.6,
		hold = true,
		active = { 0.32, 0.58 },
		keys = {
			{ t = 0 },
			{ t = 0.3, ease = "inout", R = P(-45, 45, -30), L = P(0, 30), W = B(-14, 28), N = B(-6, -10), G = G(-45) },
			{ t = 0.46, ease = "linear", R = P(40, -30, -30), L = P(60, -10), W = B(4, -10), N = B(4, 6), G = G(-45) },
			{ t = 0.6, R = P(75, -60, -30), L = P(80, -25), W = B(10, -20), N = B(6, 10), G = G(-45) },
			{ t = 1, ease = "inout" },
		},
	},

	-- Sarim (shield): the tower shield driven straight forward
	ShieldBash = {
		duration = 0.42,
		hold = true,
		active = { 0.3, 0.6 },
		keys = {
			{ t = 0 },
			{ t = 0.28, ease = "inout", R = T(0, 0, 1.1) * P(-4, 4), L = P(50, -30), W = B(2, -18), N = B(0, 8) },
			{ t = 0.44, ease = "linear", R = T(0, 0, -2.2) * P(-4, 0), L = P(40, -20), W = B(-8, 8), N = B(0, -4) },
			{ t = 0.6, R = T(0, 0, -2.4) * P(-4, 0), L = P(40, -20), W = B(-10, 10), N = B(0, -6) },
			{ t = 1, ease = "inout" },
		},
	},

	-- Hassad: the scythe hooked far back on the right, then reaped in a wide flat arc
	-- to the left (shaft and blade both hit: hitFromGrip; the tip gives the edge bonus)
	ScytheReap = {
		duration = 0.54,
		hold = true,
		active = { 0.3, 0.6 },
		keys = {
			{ t = 0 },
			{ t = 0.28, ease = "inout", R = P(10, -85), L = P(50, -40), W = B(4, -32), N = B(0, 16), G = G(-60) },
			{ t = 0.5, ease = "linear", R = P(-10, 70), L = P(40, 30), W = B(-8, 34), N = B(0, -14), G = G(-60) },
			{ t = 0.64, R = P(-14, 85), L = P(35, 40), W = B(-10, 40), N = B(0, -18), G = G(-60) },
			{ t = 1, ease = "inout" },
		},
	},
	-- Hassad's return cut: the same reap mirrored, from the left back to the right
	ScytheReapBack = {
		duration = 0.5,
		hold = true,
		active = { 0.3, 0.6 },
		keys = {
			{ t = 0 },
			{ t = 0.28, ease = "inout", R = P(10, 75), L = P(50, 35), W = B(4, 30), N = B(0, -14), G = G(-60) },
			{ t = 0.5, ease = "linear", R = P(-10, -80), L = P(40, -40), W = B(-8, -34), N = B(0, 14), G = G(-60) },
			{ t = 0.64, R = P(-14, -90), L = P(35, -45), W = B(-10, -40), N = B(0, 18), G = G(-60) },
			{ t = 1, ease = "inout" },
		},
	},

	-- Barq: three katana cuts (right-to-left, left-to-right, a finishing thrust)
	KatanaRight = {
		duration = 0.34,
		hold = true,
		active = { 0.2, 0.55 },
		keys = {
			{ t = 0 },
			{ t = 0.2, ease = "inout", R = P(-5, -75), W = B(2, -28), G = G(-70) },
			{ t = 0.45, ease = "linear", R = P(-14, 60), W = B(-6, 26), N = B(0, 10), G = G(-70) },
			{ t = 0.6, R = P(-18, 70), W = B(-8, 30), N = B(0, 12), G = G(-70) },
			{ t = 1, ease = "inout" },
		},
	},
	KatanaLeft = {
		duration = 0.34,
		hold = true,
		active = { 0.2, 0.55 },
		keys = {
			{ t = 0 },
			{ t = 0.2, ease = "inout", R = P(10, 65), W = B(2, 28), G = G(-70) },
			{ t = 0.45, ease = "linear", R = P(-14, -75), W = B(-6, -26), N = B(0, -10), G = G(-70) },
			{ t = 0.6, R = P(-18, -85), W = B(-8, -30), N = B(0, -12), G = G(-70) },
			{ t = 1, ease = "inout" },
		},
	},
	KatanaThrust = {
		duration = 0.4,
		hold = true,
		active = { 0.3, 0.6 },
		keys = {
			{ t = 0 },
			{ t = 0.28, ease = "inout", R = T(0, 0.1, 1.2) * P(-4, -4), W = B(4, -24), N = B(0, 12), G = G(-90) },
			{ t = 0.44, ease = "linear", R = T(0, 0, -2) * P(-6, 0), W = B(-10, 8), N = B(0, -6), G = G(-90) },
			{ t = 0.62, R = T(0, 0, -2.2) * P(-6, 0), W = B(-12, 10), N = B(0, -6), G = G(-90) },
			{ t = 1, ease = "inout" },
		},
	},

	-------------------------------------------------------------------------
	-- Other one-shots (abilities, guns)
	-------------------------------------------------------------------------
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
	-- Barq's counter guard: blade across the body
	Guard = { R = A(rad(35), rad(70), 0), W = A(rad(5), 0, 0), G = A(0, 0, rad(90)) },
	DrawBow = { L = A(rad(90), rad(-40), 0) * T(0, 1.2, 0), R = A(rad(12), 0, 0), N = A(0, rad(-10), 0) },
}

-- Which fields each style moves (used for the hold pose)
for _, style in STYLES do
	if style.keys then
		local used = {}
		for _, key in style.keys do
			for _, field in SwingStyles.FIELDS do
				if key[field] then
					used[field] = true
				end
			end
		end
		style.fields = used
	end
end

SwingStyles.Styles = STYLES
SwingStyles.Poses = POSES

---------------------------------------------------------------------------
-- Sampling
---------------------------------------------------------------------------

local EASE = {
	out = function(x)
		return 1 - (1 - x) * (1 - x)
	end,
	["in"] = function(x)
		return x * x
	end,
	inout = function(x)
		return if x < 0.5 then 2 * x * x else 1 - 2 * (1 - x) * (1 - x)
	end,
	linear = function(x)
		return x
	end,
}

-- Offset of one field at time t (0..1). from = offsets the swing started from
-- (blends the first segment from the previous pose instead of from rest).
function SwingStyles.sampleField(keys, t: number, field: string, from): CFrame
	local previous = keys[1]
	for i = 2, #keys do
		local key = keys[i]
		if t <= key.t then
			local a = previous[field] or ID
			if i == 2 and from and from[field] then
				a = from[field]
			end
			local b = key[field] or ID
			local span = key.t - previous.t
			local ease = EASE[key.ease or "out"] or EASE.out
			local alpha = if span > 0 then ease(math.clamp((t - previous.t) / span, 0, 1)) else 1
			return a:Lerp(b, alpha)
		end
		previous = key
	end
	return keys[#keys][field] or ID
end

-- All offsets of a style at time t (0..1): { R = CFrame, L = ..., W, N, G }
function SwingStyles.sample(style, t: number, from)
	local offsets = {}
	for _, field in SwingStyles.FIELDS do
		offsets[field] = SwingStyles.sampleField(style.keys, t, field, from)
	end
	return offsets
end

function SwingStyles.get(name: string?)
	return name and STYLES[name]
end

-- The swing a melee ability plays for a combo step (1, 2, 3...)
function SwingStyles.forAbility(def, step: number?): string
	if def.swings then
		local count = #def.swings
		return def.swings[((step or 1) - 1) % count + 1]
	end
	return def.swing or "SlashRight"
end

return SwingStyles
