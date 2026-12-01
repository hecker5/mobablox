-- Hero outfits built from parts. Each piece is welded to a body part.
--
-- Sizes and positions are relative to the body part, so outfits fit any avatar size:
--   scale : piece size = limb size * scale (+ add, in studs)
--   at    : position in "half sizes" of the limb (1 = on the surface). -Z is the front.
--   shift : extra offset in studs
--   rot   : rotation in degrees (x, y, z)
-- To tweak a hero's look, change the numbers here.
--
-- Heroes with a real 3D model in ReplicatedStorage/KafuAssets/<HeroId>/Body use that
-- instead (see applyModelBody); these pieces are the fallback.

local KafuAssets = require(script.Parent.KafuAssets)

local HeroCosmetics = {}

local v = Vector3.new
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local WHITE = rgb(240, 236, 228)
local GOLD = rgb(215, 170, 70)
local BRONZE = rgb(170, 110, 55)
local STEEL = rgb(175, 182, 195)
local DARK = rgb(35, 30, 32)
local LEATHER = rgb(95, 62, 38)

-- R6 fallback names
HeroCosmetics.LimbFallback = {
	UpperTorso = "Torso",
	LowerTorso = "Torso",
	LeftUpperArm = "Left Arm",
	RightUpperArm = "Right Arm",
	LeftLowerArm = "Left Arm",
	RightLowerArm = "Right Arm",
	LeftUpperLeg = "Left Leg",
	RightUpperLeg = "Right Leg",
}

-- Body colors (head keeps the player's skin color)
HeroCosmetics.BodyColors = {
	Tuwaiq = { torso = rgb(120, 85, 55), arms = rgb(150, 110, 70), legs = rgb(70, 55, 40) },
	Sarim = { torso = rgb(60, 75, 110), arms = rgb(90, 100, 130), legs = rgb(40, 45, 60) },
	Hassad = { torso = rgb(45, 30, 60), arms = rgb(60, 40, 75), legs = rgb(25, 20, 30) },
	Barq = { torso = rgb(25, 45, 75), arms = rgb(30, 55, 90), legs = rgb(20, 25, 40) },
	Raad = { torso = rgb(95, 90, 60), arms = rgb(120, 110, 70), legs = rgb(60, 55, 40) },
	Theeb = { torso = rgb(70, 85, 60), arms = rgb(95, 100, 85), legs = rgb(55, 50, 45) },
	Siraj = { torso = WHITE, arms = WHITE, legs = rgb(220, 215, 205) },
	Najma = { torso = rgb(80, 60, 130), arms = rgb(110, 90, 160), legs = rgb(50, 40, 80) },
	Dirgham = { torso = rgb(140, 40, 35), arms = rgb(160, 120, 60), legs = rgb(70, 45, 30) },
	Sakhr = { torso = rgb(95, 85, 78), arms = rgb(115, 100, 90), legs = rgb(60, 52, 48) },
	Ghaith = { torso = WHITE, arms = rgb(200, 225, 240), legs = rgb(60, 90, 120) },
	Reem = { torso = rgb(70, 130, 85), arms = rgb(210, 190, 150), legs = rgb(80, 70, 50) },
}

local function piece(limb, props)
	props.limb = limb
	return props
end

HeroCosmetics.Pieces = {
	Tuwaiq = {
		-- Red shemagh with a black agal
		piece("Head", { scale = v(1.12, 0.3, 1.12), at = v(0, 0.95, 0), color = rgb(190, 40, 40), material = "Fabric" }),
		piece("Head", { scale = v(1.12, 0.95, 0.1), at = v(0, 0.05, 1.05), color = rgb(190, 40, 40), material = "Fabric" }),
		piece("Head", { scale = v(0.1, 0.9, 1.05), at = v(1.02, 0.05, 0.1), color = WHITE, material = "Fabric" }),
		piece("Head", { scale = v(0.1, 0.9, 1.05), at = v(-1.02, 0.05, 0.1), color = WHITE, material = "Fabric" }),
		piece("Head", { scale = v(1.16, 0.12, 1.16), at = v(0, 0.85, 0), color = DARK, material = "SmoothPlastic", shape = "Cylinder", rot = v(0, 0, 90) }),
		-- Bronze armor
		piece("LeftUpperArm", { scale = v(1.35, 0.45, 1.35), at = v(0, 0.85, 0), color = BRONZE, material = "Metal" }),
		piece("RightUpperArm", { scale = v(1.35, 0.45, 1.35), at = v(0, 0.85, 0), color = BRONZE, material = "Metal" }),
		piece("UpperTorso", { scale = v(0.85, 0.6, 0.12), at = v(0, 0.15, -1.05), color = BRONZE, material = "Metal" }),
		piece("UpperTorso", { scale = v(0.3, 0.3, 0.13), at = v(0, 0.2, -1.12), color = GOLD, material = "Neon" }),
		-- Brown bisht with gold trim
		piece("UpperTorso", { scale = v(1.12, 1.9, 0.1), at = v(0, -0.6, 1.08), color = rgb(105, 70, 40), material = "Fabric" }),
		piece("UpperTorso", { scale = v(0.08, 1.9, 0.12), at = v(1.05, -0.6, 1.08), color = GOLD, material = "Metal" }),
		piece("UpperTorso", { scale = v(0.08, 1.9, 0.12), at = v(-1.05, -0.6, 1.08), color = GOLD, material = "Metal" }),
	},
	Sarim = {
		-- Steel helmet with a blue plume
		piece("Head", { scale = v(1.15, 0.55, 1.15), at = v(0, 0.75, 0), color = STEEL, material = "Metal" }),
		piece("Head", { scale = v(1.15, 0.12, 0.12), at = v(0, 0.2, -1.05), color = DARK, material = "Metal" }),
		piece("Head", { scale = v(0.18, 0.7, 0.95), at = v(0, 1.55, 0.25), color = rgb(70, 120, 255), material = "Neon" }),
		-- Heavy pauldrons
		piece("LeftUpperArm", { scale = v(1.5, 0.55, 1.5), at = v(0, 0.85, 0), color = STEEL, material = "Metal" }),
		piece("RightUpperArm", { scale = v(1.5, 0.55, 1.5), at = v(0, 0.85, 0), color = STEEL, material = "Metal" }),
		piece("UpperTorso", { scale = v(0.9, 0.75, 0.12), at = v(0, 0.1, -1.05), color = STEEL, material = "Metal" }),
		piece("UpperTorso", { scale = v(0.12, 0.6, 0.13), at = v(0, 0.1, -1.12), color = rgb(70, 120, 255), material = "Neon" }),
		-- Blue cape
		piece("UpperTorso", { scale = v(1.1, 2.3, 0.1), at = v(0, -0.85, 1.08), color = rgb(40, 70, 160), material = "Fabric" }),
	},
	Hassad = {
		-- Dark hood
		piece("Head", { scale = v(1.25, 0.55, 1.25), at = v(0, 0.8, 0.05), color = rgb(40, 22, 55), material = "Fabric" }),
		piece("Head", { scale = v(0.12, 1.05, 1.2), at = v(1.05, 0.1, 0.05), color = rgb(40, 22, 55), material = "Fabric" }),
		piece("Head", { scale = v(0.12, 1.05, 1.2), at = v(-1.05, 0.1, 0.05), color = rgb(40, 22, 55), material = "Fabric" }),
		piece("Head", { scale = v(1.25, 1.1, 0.12), at = v(0, 0.05, 1.08), color = rgb(40, 22, 55), material = "Fabric" }),
		piece("Head", { scale = v(1.0, 0.25, 0.45), at = v(0, 0.95, -0.95), color = rgb(40, 22, 55), material = "Fabric", rot = v(-15, 0, 0) }),
		-- Glowing eyes
		piece("Head", { scale = v(0.16, 0.07, 0.04), at = v(0.32, 0.15, -1.03), color = rgb(200, 90, 255), material = "Neon" }),
		piece("Head", { scale = v(0.16, 0.07, 0.04), at = v(-0.32, 0.15, -1.03), color = rgb(200, 90, 255), material = "Neon" }),
		-- Tattered cloak
		piece("UpperTorso", { scale = v(1.15, 2.2, 0.1), at = v(0, -0.75, 1.08), color = rgb(30, 18, 40), material = "Fabric" }),
		piece("LowerTorso", { scale = v(0.25, 0, 0.08), add = v(0, 1.4, 0), at = v(-0.65, -1, 1.1), shift = v(0, -0.6, 0), color = rgb(30, 18, 40), material = "Fabric", rot = v(0, 0, 6) }),
		piece("LowerTorso", { scale = v(0.25, 0, 0.08), add = v(0, 1.8, 0), at = v(0, -1, 1.1), shift = v(0, -0.8, 0), color = rgb(30, 18, 40), material = "Fabric" }),
		piece("LowerTorso", { scale = v(0.25, 0, 0.08), add = v(0, 1.3, 0), at = v(0.65, -1, 1.1), shift = v(0, -0.55, 0), color = rgb(30, 18, 40), material = "Fabric", rot = v(0, 0, -6) }),
		piece("UpperTorso", { scale = v(0.08, 1.6, 0.05), at = v(0.4, 0, -1.04), color = rgb(170, 60, 220), material = "Neon" }),
	},
	Barq = {
		-- Mask and headband with ribbons
		piece("Head", { scale = v(1.04, 0.45, 0.1), at = v(0, -0.5, -1.03), color = rgb(20, 30, 55), material = "Fabric" }),
		piece("Head", { scale = v(1.07, 0.16, 1.07), at = v(0, 0.5, 0), color = rgb(90, 220, 255), material = "Neon" }),
		piece("Head", { scale = v(0.14, 0.9, 0.05), at = v(0.2, 0.1, 1.15), color = rgb(90, 220, 255), material = "Neon", rot = v(25, 0, 10) }),
		piece("Head", { scale = v(0.14, 0.75, 0.05), at = v(-0.2, 0.15, 1.15), color = rgb(90, 220, 255), material = "Neon", rot = v(30, 0, -12) }),
		-- Glowing lines on the vest
		piece("UpperTorso", { scale = v(0.07, 1.7, 0.05), at = v(0.55, 0, -1.04), color = rgb(90, 220, 255), material = "Neon" }),
		piece("UpperTorso", { scale = v(0.07, 1.7, 0.05), at = v(-0.55, 0, -1.04), color = rgb(90, 220, 255), material = "Neon" }),
		-- Scabbard on the back
		piece("UpperTorso", { scale = v(0.13, 0, 0.13), add = v(0, 4.2, 0), at = v(0, 0, 1.25), color = DARK, material = "SmoothPlastic", rot = v(0, 0, 35) }),
		piece("UpperTorso", { scale = v(0.16, 0.06, 0.16), at = v(0.55, 0.85, 1.25), color = GOLD, material = "Metal", rot = v(0, 0, 35) }),
	},
	Raad = {
		-- Goggles on the forehead
		piece("Head", { scale = v(1.07, 0.16, 1.07), at = v(0, 0.6, 0), color = DARK, material = "Fabric" }),
		piece("Head", { scale = v(0.12, 0.32, 0.32), at = v(0.32, 0.62, -1.08), color = rgb(255, 200, 60), material = "Glass", shape = "Cylinder", rot = v(0, 90, 0) }),
		piece("Head", { scale = v(0.12, 0.32, 0.32), at = v(-0.32, 0.62, -1.08), color = rgb(255, 200, 60), material = "Glass", shape = "Cylinder", rot = v(0, 90, 0) }),
		-- Ammo belt across the chest
		piece("UpperTorso", { scale = v(0.2, 0, 0.1), add = v(0, 2.6, 0), at = v(0, 0, -1.08), color = rgb(185, 150, 70), material = "Metal", rot = v(0, 0, 40) }),
		piece("UpperTorso", { scale = v(0.2, 0, 0.1), add = v(0, 2.6, 0), at = v(0, 0, 1.08), color = rgb(185, 150, 70), material = "Metal", rot = v(0, 0, -40) }),
		piece("RightUpperArm", { scale = v(1.3, 0.45, 1.3), at = v(0, 0.85, 0), color = rgb(95, 90, 60), material = "Metal" }),
		piece("UpperTorso", { scale = v(0.25, 0.25, 0.05), at = v(-0.5, 0.45, -1.06), color = rgb(255, 200, 60), material = "Neon" }),
	},
	Theeb = {
		-- Wolf hood: head, ears, snout, eyes
		piece("Head", { scale = v(1.15, 0.5, 1.15), at = v(0, 0.75, 0), color = rgb(120, 115, 110), material = "Fabric" }),
		piece("Head", { scale = v(0.22, 0.45, 0.12), at = v(0.55, 1.4, 0), color = rgb(120, 115, 110), material = "Fabric", rot = v(0, 0, -15) }),
		piece("Head", { scale = v(0.22, 0.45, 0.12), at = v(-0.55, 1.4, 0), color = rgb(120, 115, 110), material = "Fabric", rot = v(0, 0, 15) }),
		piece("Head", { scale = v(1.15, 0.9, 0.12), at = v(0, 0.1, 1.06), color = rgb(120, 115, 110), material = "Fabric" }),
		piece("Head", { scale = v(0.45, 0.3, 0.45), at = v(0, 0.75, -1.15), color = rgb(100, 95, 90), material = "Fabric" }),
		piece("Head", { scale = v(0.14, 0.06, 0.04), at = v(0.3, 0.5, -1.04), color = rgb(140, 255, 120), material = "Neon" }),
		piece("Head", { scale = v(0.14, 0.06, 0.04), at = v(-0.3, 0.5, -1.04), color = rgb(140, 255, 120), material = "Neon" }),
		-- Green scarf and pack
		piece("UpperTorso", { scale = v(1.06, 0.22, 1.06), at = v(0, 0.92, 0), color = rgb(70, 120, 60), material = "Fabric" }),
		piece("UpperTorso", { scale = v(0.25, 0.9, 0.08), at = v(0.4, 0.3, -1.06), color = rgb(70, 120, 60), material = "Fabric" }),
		piece("UpperTorso", { scale = v(0.65, 0.8, 0.35), at = v(0, -0.05, 1.3), color = LEATHER, material = "Fabric" }),
	},
	Siraj = {
		-- Small white turban with a gem
		piece("Head", { scale = v(1.15, 0.45, 1.15), at = v(0, 0.8, 0), color = WHITE, material = "Fabric" }),
		piece("Head", { scale = v(0.2, 0.2, 0.06), at = v(0, 0.8, -1.04), color = rgb(255, 190, 90), material = "Neon" }),
		-- Long thobe skirt
		piece("LowerTorso", { scale = v(1.08, 0, 1.12), add = v(0, 2.6, 0), at = v(0, -1, 0), shift = v(0, -1.2, 0), color = WHITE, material = "Fabric" }),
		-- Black bisht with gold edges
		piece("UpperTorso", { scale = v(1.14, 1.8, 0.1), at = v(0, -0.5, 1.08), color = rgb(30, 28, 30), material = "Fabric" }),
		piece("UpperTorso", { scale = v(0.08, 1.9, 0.1), at = v(0.6, -0.4, -1.06), color = GOLD, material = "Metal" }),
		piece("UpperTorso", { scale = v(0.08, 1.9, 0.1), at = v(-0.6, -0.4, -1.06), color = GOLD, material = "Metal" }),
	},
	Najma = {
		-- Floating star crown
		piece("Head", { scale = v(0, 0, 0), add = v(0.35, 0.35, 0.35), at = v(0, 1, 0), shift = v(0, 0.6, -0.4), color = rgb(255, 230, 140), material = "Neon", shape = "Ball" }),
		piece("Head", { scale = v(0, 0, 0), add = v(0.3, 0.3, 0.3), at = v(0, 1, 0), shift = v(0.45, 0.55, -0.1), color = rgb(200, 170, 255), material = "Neon", shape = "Ball" }),
		piece("Head", { scale = v(0, 0, 0), add = v(0.3, 0.3, 0.3), at = v(0, 1, 0), shift = v(-0.45, 0.55, -0.1), color = rgb(200, 170, 255), material = "Neon", shape = "Ball" }),
		piece("Head", { scale = v(0, 0, 0), add = v(0.25, 0.25, 0.25), at = v(0, 1, 0), shift = v(0.3, 0.5, 0.35), color = rgb(255, 230, 140), material = "Neon", shape = "Ball" }),
		piece("Head", { scale = v(0, 0, 0), add = v(0.25, 0.25, 0.25), at = v(0, 1, 0), shift = v(-0.3, 0.5, 0.35), color = rgb(255, 230, 140), material = "Neon", shape = "Ball" }),
		-- Violet cape and a star on the chest
		piece("UpperTorso", { scale = v(1.1, 2.2, 0.1), at = v(0, -0.8, 1.08), color = rgb(90, 60, 170), material = "Fabric" }),
		piece("UpperTorso", { scale = v(0.3, 0.3, 0.06), at = v(0, 0.3, -1.06), color = rgb(255, 230, 140), material = "Neon", rot = v(0, 0, 45) }),
		piece("UpperTorso", { scale = v(0.3, 0.3, 0.06), at = v(0, 0.3, -1.07), color = rgb(255, 230, 140), material = "Neon" }),
	},
	Dirgham = {
		-- Golden helm with a lion's mane
		piece("Head", { scale = v(1.15, 0.45, 1.15), at = v(0, 0.8, 0), color = GOLD, material = "Metal" }),
		piece("Head", { scale = v(1.45, 1.5, 0.35), at = v(0, 0.05, 1.1), color = rgb(185, 110, 40), material = "Fabric" }),
		piece("Head", { scale = v(0.35, 1.4, 1.25), at = v(1.15, 0, 0.15), color = rgb(185, 110, 40), material = "Fabric" }),
		piece("Head", { scale = v(0.35, 1.4, 1.25), at = v(-1.15, 0, 0.15), color = rgb(185, 110, 40), material = "Fabric" }),
		piece("Head", { scale = v(1.35, 0.45, 1.1), at = v(0, 1.25, 0.25), color = rgb(160, 90, 30), material = "Fabric" }),
		piece("Head", { scale = v(0.16, 0.06, 0.04), at = v(0.32, 0.15, -1.03), color = rgb(255, 200, 70), material = "Neon" }),
		piece("Head", { scale = v(0.16, 0.06, 0.04), at = v(-0.32, 0.15, -1.03), color = rgb(255, 200, 70), material = "Neon" }),
		-- Golden pauldrons and a lion emblem
		piece("LeftUpperArm", { scale = v(1.55, 0.6, 1.55), at = v(0, 0.85, 0), color = GOLD, material = "Metal" }),
		piece("RightUpperArm", { scale = v(1.55, 0.6, 1.55), at = v(0, 0.85, 0), color = GOLD, material = "Metal" }),
		piece("UpperTorso", { scale = v(0.9, 0.75, 0.12), at = v(0, 0.1, -1.05), color = rgb(90, 70, 50), material = "Metal" }),
		piece("UpperTorso", { scale = v(0.35, 0.35, 0.13), at = v(0, 0.2, -1.13), color = rgb(255, 190, 60), material = "Neon", rot = v(0, 0, 45) }),
		-- Red cape
		piece("UpperTorso", { scale = v(1.2, 2.4, 0.1), at = v(0, -0.9, 1.08), color = rgb(150, 30, 30), material = "Fabric" }),
		piece("UpperTorso", { scale = v(1.2, 0.1, 0.12), at = v(0, 0.95, 1.08), color = GOLD, material = "Metal" }),
	},
	Sakhr = {
		-- Rocky pauldrons with glowing cracks, and floating stones above the shoulders
		piece("LeftUpperArm", { scale = v(1.7, 0.8, 1.7), at = v(0, 0.9, 0), color = rgb(110, 95, 85), material = "Slate", rot = v(0, 20, 8) }),
		piece("RightUpperArm", { scale = v(1.7, 0.8, 1.7), at = v(0, 0.9, 0), color = rgb(110, 95, 85), material = "Slate", rot = v(0, -20, -8) }),
		piece("LeftUpperArm", { scale = v(1.72, 0.1, 1.72), at = v(0, 0.8, 0), color = rgb(255, 130, 50), material = "Neon", rot = v(0, 20, 8) }),
		piece("RightUpperArm", { scale = v(1.72, 0.1, 1.72), at = v(0, 0.8, 0), color = rgb(255, 130, 50), material = "Neon", rot = v(0, -20, -8) }),
		piece("UpperTorso", { scale = v(1.0, 0.85, 0.2), at = v(0, 0.1, -1.08), color = rgb(100, 88, 80), material = "Slate" }),
		piece("UpperTorso", { scale = v(0.08, 0.7, 0.05), at = v(0.2, 0.1, -1.25), color = rgb(255, 130, 50), material = "Neon", rot = v(0, 0, 25) }),
		piece("UpperTorso", { scale = v(0.08, 0.5, 0.05), at = v(-0.3, 0.2, -1.25), color = rgb(255, 130, 50), material = "Neon", rot = v(0, 0, -30) }),
		piece("UpperTorso", { scale = v(0.35, 0.35, 0.35), at = v(1.1, 1.6, 0.3), color = rgb(110, 95, 85), material = "Slate", rot = v(30, 20, 10) }),
		piece("UpperTorso", { scale = v(0.28, 0.28, 0.28), at = v(-1.2, 1.8, 0.1), color = rgb(110, 95, 85), material = "Slate", rot = v(10, 40, 20) }),
		piece("UpperTorso", { scale = v(0.22, 0.22, 0.22), at = v(0, 2.2, 0.9), color = rgb(110, 95, 85), material = "Slate", rot = v(45, 10, 0) }),
		-- Stone brow and glowing eyes
		piece("Head", { scale = v(1.12, 0.3, 1.12), at = v(0, 0.85, 0), color = rgb(110, 95, 85), material = "Slate" }),
		piece("Head", { scale = v(0.18, 0.08, 0.04), at = v(0.32, 0.2, -1.03), color = rgb(255, 130, 50), material = "Neon" }),
		piece("Head", { scale = v(0.18, 0.08, 0.04), at = v(-0.32, 0.2, -1.03), color = rgb(255, 130, 50), material = "Neon" }),
	},
	Ghaith = {
		-- Blue shemagh with a black agal
		piece("Head", { scale = v(1.12, 0.3, 1.12), at = v(0, 0.95, 0), color = rgb(60, 120, 200), material = "Fabric" }),
		piece("Head", { scale = v(1.12, 0.95, 0.1), at = v(0, 0.05, 1.05), color = rgb(60, 120, 200), material = "Fabric" }),
		piece("Head", { scale = v(0.1, 0.9, 1.05), at = v(1.02, 0.05, 0.1), color = WHITE, material = "Fabric" }),
		piece("Head", { scale = v(0.1, 0.9, 1.05), at = v(-1.02, 0.05, 0.1), color = WHITE, material = "Fabric" }),
		piece("Head", { scale = v(1.16, 0.12, 1.16), at = v(0, 0.85, 0), color = DARK, material = "SmoothPlastic", shape = "Cylinder", rot = v(0, 0, 90) }),
		-- White bisht with blue trim
		piece("UpperTorso", { scale = v(1.14, 1.9, 0.1), at = v(0, -0.55, 1.08), color = WHITE, material = "Fabric" }),
		piece("UpperTorso", { scale = v(0.08, 1.9, 0.1), at = v(0.6, -0.4, -1.06), color = rgb(90, 190, 255), material = "Neon" }),
		piece("UpperTorso", { scale = v(0.08, 1.9, 0.1), at = v(-0.6, -0.4, -1.06), color = rgb(90, 190, 255), material = "Neon" }),
		-- Water drops floating over the shoulders
		piece("UpperTorso", { scale = v(0, 0, 0), add = v(0.35, 0.45, 0.35), at = v(1.2, 1.5, 0), color = rgb(90, 190, 255), material = "Glass", shape = "Ball" }),
		piece("UpperTorso", { scale = v(0, 0, 0), add = v(0.3, 0.3, 0.3), at = v(-1.25, 1.7, 0.2), color = rgb(90, 190, 255), material = "Glass", shape = "Ball" }),
		piece("UpperTorso", { scale = v(0, 0, 0), add = v(0.25, 0.25, 0.25), at = v(0.2, 2.0, 1.0), color = rgb(150, 220, 255), material = "Neon", shape = "Ball" }),
	},
	Reem = {
		-- Green headscarf and small golden gazelle horns
		piece("Head", { scale = v(1.15, 0.45, 1.15), at = v(0, 0.8, 0.05), color = rgb(70, 140, 90), material = "Fabric" }),
		piece("Head", { scale = v(1.15, 1.0, 0.12), at = v(0, 0.05, 1.06), color = rgb(70, 140, 90), material = "Fabric" }),
		piece("Head", { scale = v(0.1, 0, 0.1), add = v(0, 0.9, 0), at = v(0.4, 1, 0.2), shift = v(0, 0.4, 0.1), color = GOLD, material = "Metal", rot = v(-25, 0, -12) }),
		piece("Head", { scale = v(0.1, 0, 0.1), add = v(0, 0.9, 0), at = v(-0.4, 1, 0.2), shift = v(0, 0.4, 0.1), color = GOLD, material = "Metal", rot = v(-25, 0, 12) }),
		piece("Head", { scale = v(0.2, 0.2, 0.05), at = v(0, 0.75, -1.04), color = rgb(130, 235, 150), material = "Neon", rot = v(0, 0, 45) }),
		-- Light cloak and a quiver of glowing arrows
		piece("UpperTorso", { scale = v(1.1, 2.0, 0.1), at = v(0, -0.65, 1.08), color = rgb(225, 210, 170), material = "Fabric" }),
		piece("UpperTorso", { scale = v(0.3, 0, 0.3), add = v(0, 2.4, 0), at = v(0.45, 0.2, 1.35), color = rgb(95, 62, 38), material = "Fabric", shape = "Cylinder", rot = v(0, 0, 80) }),
		piece("UpperTorso", { scale = v(0.06, 0, 0.06), add = v(0, 0.8, 0), at = v(0.55, 1.45, 1.35), color = rgb(130, 235, 150), material = "Neon", rot = v(0, 0, -10) }),
		piece("UpperTorso", { scale = v(0.06, 0, 0.06), add = v(0, 0.8, 0), at = v(0.35, 1.5, 1.4), color = rgb(130, 235, 150), material = "Neon", rot = v(0, 0, -10) }),
	},
}

-- Team armband (left arm) so allies and enemies are easy to tell apart
HeroCosmetics.Armband = { limb = "LeftUpperArm", scale = v(1.1, 0.22, 1.1), at = v(0, -0.3, 0), material = "Neon" }

---------------------------------------------------------------------------
-- Real 3D models (ReplicatedStorage/KafuAssets/<HeroId>/Body)
---------------------------------------------------------------------------

local R15_PARTS = {}
for _, item in Enum.BodyPartR15:GetEnumItems() do
	R15_PARTS[item.Name] = item
end

-- Marks instances that belong to the hero's model so the outfit code keeps them.
HeroCosmetics.ModelAttribute = "KafuModel"

-- Swaps the character's R15 body parts for the hero's model and adds its accessories.
-- Returns true when the model was applied; false means "use the built-from-parts outfit".
function HeroCosmetics.applyModelBody(character: Model, heroId: string): boolean
	local body = KafuAssets.get(heroId, "Body")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not body or not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return false
	end

	local replaced = 0
	for _, source in body:GetChildren() do
		local bodyPart = R15_PARTS[source.Name]
		if bodyPart and source:IsA("BasePart") and bodyPart ~= Enum.BodyPartR15.RootPart and bodyPart ~= Enum.BodyPartR15.Unknown then
			local clone = source:Clone()
			-- The source rig's joints point at its own parts; the humanoid builds new ones
			for _, child in clone:GetChildren() do
				if child:IsA("JointInstance") or child:IsA("WeldConstraint") then
					child:Destroy()
				end
			end
			clone.Anchored = false
			clone:SetAttribute(HeroCosmetics.ModelAttribute, true)
			if humanoid:ReplaceBodyPartR15(bodyPart, clone) then
				replaced += 1
			else
				clone:Destroy()
				warn("[KAFU] could not swap body part", source.Name, "for", heroId)
			end
		end
	end
	if replaced == 0 then
		return false
	end

	for _, source in body:GetChildren() do
		if source:IsA("Accessory") then
			local accessory = source:Clone()
			accessory:SetAttribute(HeroCosmetics.ModelAttribute, true)
			-- Cape, mane and helmet are looks only: shots go through them, so the hitbox is the body
			for _, part in accessory:GetDescendants() do
				if part:IsA("BasePart") then
					part.CanQuery = false
					part.CanCollide = false
					part.CanTouch = false
					part.Massless = true
				end
			end
			humanoid:AddAccessory(accessory)
		end
	end

	local sourceHumanoid = body:FindFirstChildOfClass("Humanoid")
	if sourceHumanoid then
		humanoid.HipHeight = sourceHumanoid.HipHeight
	end
	-- The model brings its own colors and textures
	local bodyColors = character:FindFirstChildOfClass("BodyColors")
	if bodyColors then
		bodyColors:Destroy()
	end
	return true
end

-- Builds one piece for a limb. Returns the part and the weld offset.
function HeroCosmetics.makePiece(spec, limb: BasePart, color: Color3?)
	local size = limb.Size * (spec.scale or v(1, 1, 1)) + (spec.add or Vector3.zero)
	size = v(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
	local part = Instance.new("Part")
	part.Name = "Cosmetic"
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if spec.shape then
		part.Shape = Enum.PartType[spec.shape]
	end
	if spec.shape == "Cylinder" and spec.rot and spec.rot.Z ~= 0 then
		-- Vertical cylinder: length runs along X before rotation
		size = v(size.Y, size.X, size.Z)
	end
	part.Size = size
	part.Color = color or spec.color or Color3.new(1, 1, 1)
	part.Material = Enum.Material[spec.material or "SmoothPlastic"]
	local at = (spec.at or Vector3.zero) * (limb.Size / 2)
	local rot = spec.rot or Vector3.zero
	local offset = CFrame.new(at + (spec.shift or Vector3.zero)) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
	return part, offset
end

return HeroCosmetics
