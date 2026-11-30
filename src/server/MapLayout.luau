-- Layout of the map "الدرعية" (Diriyah): a Najdi mud-brick village at sunset.
--
-- The map runs along the X axis. Gold spawns on the west (x < 0) and Teal on
-- the east (x > 0). `half` describes the Gold side only; MapBuilder mirrors it
-- (x -> -x) for Teal so both sides are identical. `center` is built once.
--
--   z+  North: Palm grove lane (مزرعة النخيل) + the big palace behind the point
--   z0  Middle: Market street (السوق), the main lane
--   z-  South: Rooftops (الأسطح) on top of a house row, and the wadi (الوادي) below
--
-- Units are studs. Ground level is y = 0, the wadi floor is y = -6, rooftops are y = 12.

local MapLayout = {}

MapLayout.Colors = {
	Mud = Color3.fromRGB(196, 150, 104),
	MudDark = Color3.fromRGB(160, 116, 78),
	MudLight = Color3.fromRGB(214, 178, 132),
	Sand = Color3.fromRGB(222, 192, 142),
	WadiFloor = Color3.fromRGB(186, 154, 110),
	Wood = Color3.fromRGB(110, 74, 44),
	DoorWood = Color3.fromRGB(84, 56, 34),
	Rock = Color3.fromRGB(150, 104, 72),
	Stone = Color3.fromRGB(215, 200, 175),
	Water = Color3.fromRGB(80, 150, 190),
}

local C = MapLayout.Colors
local v = Vector3.new

MapLayout.PointPosition = v(0, 0, 0)

MapLayout.Spawn = {
	roomCenter = v(-215, 0, 0),
	roomSize = v(30, 18, 30),
	doorPosition = v(-199, 5, 0),
	doorSize = v(1.5, 10, 14),
	spawnPosition = v(-222, 0.6, 0),
}

-- Ground slabs (built once, not mirrored). Thick so trench walls look solid.
MapLayout.Ground = {
	{ pos = v(0, -6, 30), size = v(480, 12, 160), material = "Sand", color = C.Sand }, -- z -50 .. 110
	{ pos = v(0, -6, -100), size = v(480, 12, 20), material = "Sand", color = C.Sand }, -- z -110 .. -90
	{ pos = v(0, -11, -70), size = v(340, 10, 40), material = "Sandstone", color = C.WadiFloor }, -- wadi floor y = -6
	{ pos = v(-205, -6, -70), size = v(70, 12, 40), material = "Sand", color = C.Sand },
	{ pos = v(205, -6, -70), size = v(70, 12, 40), material = "Sand", color = C.Sand },
}

-- Gold half (mirrored for Teal)
MapLayout.Half = {
	-- Outer wall (west)
	{ kind = "block", pos = v(-242, 20, 0), size = v(4, 40, 228), color = C.MudDark },

	-- Spawn fort
	{ kind = "block", pos = v(-231, 9, 0), size = v(2, 18, 34), color = C.Mud },
	{ kind = "block", pos = v(-215, 9, 16), size = v(34, 18, 2), color = C.Mud },
	{ kind = "block", pos = v(-215, 9, -16), size = v(34, 18, 2), color = C.Mud },
	{ kind = "block", pos = v(-199, 9, 11.5), size = v(2, 18, 9), color = C.Mud },
	{ kind = "block", pos = v(-199, 9, -11.5), size = v(2, 18, 9), color = C.Mud },
	{ kind = "block", pos = v(-199, 14, 0), size = v(2, 8, 14), color = C.Mud },
	{ kind = "block", pos = v(-215, 18.5, 0), size = v(34, 1, 34), color = C.MudDark },
	{ kind = "tower", pos = v(-231, 0, 17), width = 7, height = 26 },
	{ kind = "tower", pos = v(-231, 0, -17), width = 7, height = 26 },
	{ kind = "tower", pos = v(-199, 0, 17), width = 6, height = 22 },
	{ kind = "tower", pos = v(-199, 0, -17), width = 6, height = 22 },
	{ kind = "lamp", pos = v(-225, 12, 10) },
	{ kind = "lamp", pos = v(-225, 12, -10) },

	-- Courtyard outside spawn
	{ kind = "palm", pos = v(-186, 0, 46), height = 20 },
	{ kind = "palm", pos = v(-172, 0, 72), height = 24 },
	{ kind = "palm", pos = v(-192, 0, 94), height = 18 },
	{ kind = "palm", pos = v(-188, 0, -38), height = 21 },
	{ kind = "crate", pos = v(-180, 0, 24), size = v(5, 4, 5) },
	{ kind = "crate", pos = v(-180, 0, -24), size = v(5, 4, 5) },
	{ kind = "well", pos = v(-172, 0, 40) },

	-- Market lane (z -14 .. 14): north shop row
	{ kind = "house", pos = v(-139, 0, 26), size = v(22, 16, 24), door = "-z", parapet = "all" },
	{ kind = "house", pos = v(-116, 0, 26), size = v(20, 20, 24), door = "-z", parapet = "all" },
	{ kind = "house", pos = v(-84, 0, 26), size = v(22, 14, 24), door = "-z", parapet = "all" },
	{ kind = "house", pos = v(-61, 0, 26), size = v(22, 18, 24), door = "-z", parapet = "all" },
	-- Market stalls (cover)
	{ kind = "awning", pos = v(-128, 0, 9), size = v(10, 7, 6), color = Color3.fromRGB(170, 50, 45) },
	{ kind = "awning", pos = v(-72, 0, 9), size = v(10, 7, 6), color = Color3.fromRGB(40, 110, 120) },
	{ kind = "crate", pos = v(-120, 0, -6), size = v(4, 3.5, 4) },
	{ kind = "crate", pos = v(-92, 0, 6), size = v(6, 4, 4) },
	{ kind = "crate", pos = v(-66, 0, -7), size = v(4, 5, 4) },
	{ kind = "lamp", pos = v(-100, 7, 13) },

	-- Rooftop row (south of market). Roofs at y = 12, linked by planks.
	{ kind = "house", pos = v(-138, 0, -27), size = v(24, 12, 26), door = "+z", parapet = "ns" },
	{ kind = "house", pos = v(-112, 0, -27), size = v(24, 12, 26), door = "+z", parapet = "ns" },
	{ kind = "house", pos = v(-86, 0, -27), size = v(24, 12, 26), door = "+z", parapet = "ns" },
	{ kind = "house", pos = v(-61, 0, -27), size = v(24, 12, 26), door = "+z", parapet = "ns" },
	{ kind = "plank", pos = v(-125, 11.75, -27), size = v(3, 0.5, 7) },
	{ kind = "plank", pos = v(-99, 11.75, -27), size = v(3, 0.5, 7) },
	{ kind = "plank", pos = v(-73.5, 11.75, -27), size = v(2, 0.5, 7) },
	{ kind = "ramp", from = v(-168, 0, -27), to = v(-150, 12, -27), width = 8 },
	{ kind = "ramp", from = v(-49, 12, -27), to = v(-30, 0, -27), width = 8 },

	-- Wadi (dry riverbed), floor at y = -6
	{ kind = "ramp", from = v(-171, 0, -70), to = v(-149, -6, -70), width = 39 },
	{ kind = "rock", pos = v(-130, -6, -62), size = v(8, 5, 6), rot = 20 },
	{ kind = "rock", pos = v(-105, -6, -80), size = v(10, 6, 7), rot = -15 },
	{ kind = "rock", pos = v(-80, -6, -66), size = v(7, 4, 9), rot = 40 },
	{ kind = "rock", pos = v(-55, -6, -82), size = v(9, 5, 6), rot = 10 },
	{ kind = "palm", pos = v(-118, -6, -86), height = 16 },
	{ kind = "palm", pos = v(-68, -6, -55), height = 14 },
	-- Low wall along the wadi edge in front of the plaza
	{ kind = "block", pos = v(-28, 1.5, -49), size = v(34, 3, 1.5), color = C.MudDark },

	-- Palm grove lane (north)
	{ kind = "wall", pos = v(-130, 2, 55), size = v(14, 4, 1.5) },
	{ kind = "wall", pos = v(-108, 2, 75), size = v(1.5, 4, 14) },
	{ kind = "wall", pos = v(-85, 2, 52), size = v(16, 4, 1.5) },
	{ kind = "wall", pos = v(-65, 2, 80), size = v(1.5, 4, 16) },
	{ kind = "wall", pos = v(-140, 2, 92), size = v(12, 4, 1.5) },
	{ kind = "palm", pos = v(-140, 0, 45), height = 22 },
	{ kind = "palm", pos = v(-125, 0, 68), height = 19 },
	{ kind = "palm", pos = v(-118, 0, 96), height = 24 },
	{ kind = "palm", pos = v(-100, 0, 50), height = 21 },
	{ kind = "palm", pos = v(-95, 0, 88), height = 18 },
	{ kind = "palm", pos = v(-78, 0, 66), height = 23 },
	{ kind = "palm", pos = v(-58, 0, 47), height = 20 },
	{ kind = "palm", pos = v(-55, 0, 98), height = 22 },
	{ kind = "palm", pos = v(-146, 0, 78), height = 20 },
	{ kind = "house", pos = v(-100, 0, 101), size = v(16, 10, 12), door = "-z", parapet = "all" },
	{ kind = "water", pos = v(-110, 0.05, 62), size = v(60, 0.1, 2) },

	-- Plaza (center, Gold side)
	{ kind = "wall", pos = v(-24, 2.25, 12), size = v(1.5, 4.5, 10) },
	{ kind = "wall", pos = v(-24, 2.25, -12), size = v(1.5, 4.5, 10) },
	{ kind = "crate", pos = v(-14, 0, 24), size = v(4, 4, 4) },
	{ kind = "crate", pos = v(-14, 0, -24), size = v(4, 4, 4) },
	{ kind = "lamp", pos = v(-40, 7, 40) },
	{ kind = "lamp", pos = v(-40, 7, -44) },

	-- Backdrop cliffs (Tuwaiq escarpment) outside the walls
	{ kind = "rock", pos = v(-200, 0, -150), size = v(90, 70, 30), rot = 5, noCollide = true },
	{ kind = "rock", pos = v(-110, 0, -160), size = v(80, 85, 30), rot = -8, noCollide = true },
	{ kind = "rock", pos = v(-30, 0, -155), size = v(70, 60, 30), rot = 12, noCollide = true },
	{ kind = "rock", pos = v(-170, 0, 150), size = v(90, 55, 30), rot = -6, noCollide = true },
	{ kind = "rock", pos = v(-70, 0, 160), size = v(90, 75, 30), rot = 9, noCollide = true },
}

-- Built once (already symmetric around x = 0)
MapLayout.Center = {
	{ kind = "block", pos = v(0, 20, 112), size = v(488, 40, 4), color = C.MudDark },
	{ kind = "block", pos = v(0, 20, -112), size = v(488, 40, 4), color = C.MudDark },

	-- The palace behind the point
	{ kind = "house", pos = v(0, 0, 78), size = v(44, 24, 34), door = "-z", parapet = "all", color = C.MudLight },
	{ kind = "tower", pos = v(-22, 0, 61), width = 8, height = 32 },
	{ kind = "tower", pos = v(22, 0, 61), width = 8, height = 32 },
	{ kind = "tower", pos = v(-22, 0, 95), width = 8, height = 32 },
	{ kind = "tower", pos = v(22, 0, 95), width = 8, height = 32 },

	-- Ramp from the wadi up into the plaza
	{ kind = "ramp", from = v(0, -6, -63), to = v(0, 0, -50), width = 20 },

	-- Plaza cover on the center line
	{ kind = "crate", pos = v(0, 0, 32), size = v(7, 3.5, 3.5) },
	{ kind = "crate", pos = v(0, 0, -32), size = v(7, 3.5, 3.5) },
	{ kind = "rock", pos = v(0, 0, 160), size = v(80, 65, 30), rot = 0, noCollide = true },
	{ kind = "rock", pos = v(70, 0, -152), size = v(60, 50, 30), rot = -4, noCollide = true },
}

-- Health packs on the Gold side (mirrored for Teal)
MapLayout.HealthPacks = {
	{ pos = v(-100, 0, -6), big = false }, -- market, by the alley
	{ pos = v(-92, 0, 70), big = true }, -- palm grove
	{ pos = v(-110, -6, -72), big = false }, -- wadi
	{ pos = v(-112, 12, -27), big = false }, -- rooftops
	{ pos = v(-36, 0, 30), big = false }, -- plaza edge
}

-- Enemy training dummies in the plaza (enemies of everyone). They walk back and forth.
MapLayout.Dummies = {
	{ pos = v(-8, 0, -22), patrol = v(5, 0, 0) },
	{ pos = v(8, 0, -22), patrol = v(5, 0, 0) },
	{ pos = v(0, 0, 38), patrol = v(7, 0, 0) },
}

-- Allied training dummies outside the Gold spawn (mirrored for Teal).
-- They lose health over time so healers can practice.
MapLayout.AllyDummies = {
	v(-170, 0, 10),
	v(-170, 0, -8),
}

return MapLayout
