--!nocheck
-- Training map lighting presets. The server applies "Maghrib" at start; a player can switch
-- to "Isha" from the menu settings (applied on their client only: Lighting changes made on a
-- client stay local).
--
-- Lighting.LightingStyle = Realistic + PrioritizeLightingQuality (the old Technology = Future)
-- are set in the place file by tools/build_place.py; scripts can't change them.

local Lighting = game:GetService("Lighting")

local TrainingLighting = {}

TrainingLighting.Presets = {
	-- Just after maghrib: a low warm sun with long shadows, orange-to-violet sky, warm lanterns.
	Maghrib = {
		lighting = {
			ClockTime = 17.85, -- the sun just above the horizon (it sets toward Roblox -X)
			GeographicLatitude = 24.7,
			Brightness = 1.3,
			Ambient = Color3.fromRGB(52, 40, 62),
			OutdoorAmbient = Color3.fromRGB(124, 100, 124),
			ColorShift_Top = Color3.fromRGB(255, 150, 90),
			ColorShift_Bottom = Color3.fromRGB(60, 40, 70),
			EnvironmentDiffuseScale = 1,
			EnvironmentSpecularScale = 0.6,
			ShadowSoftness = 0.15,
			ExposureCompensation = -0.25,
			GlobalShadows = true,
			FogEnd = 100000,
		},
		sky = { SunAngularSize = 14, MoonAngularSize = 3, StarCount = 2500, CelestialBodiesShown = true },
		atmosphere = {
			Density = 0.3,
			Offset = 0.25,
			Color = Color3.fromRGB(255, 150, 96),
			Decay = Color3.fromRGB(92, 58, 140),
			Glare = 2.2,
			Haze = 1.2,
		},
		grade = { Brightness = 0, Contrast = 0.15, Saturation = 0, TintColor = Color3.fromRGB(255, 232, 228) },
		bloom = { Intensity = 0.55, Size = 26, Threshold = 1.5 },
		sunRays = { Intensity = 0.05, Spread = 0.55 },
	},
	-- Isha: the sun is gone, a deep blue sky full of stars and a moon; the braziers and
	-- lanterns carry the scene.
	Isha = {
		lighting = {
			ClockTime = 19.4,
			GeographicLatitude = 24.7,
			Brightness = 0.6,
			Ambient = Color3.fromRGB(40, 40, 62),
			OutdoorAmbient = Color3.fromRGB(78, 84, 118),
			ColorShift_Top = Color3.fromRGB(150, 170, 230),
			ColorShift_Bottom = Color3.fromRGB(30, 30, 50),
			EnvironmentDiffuseScale = 0.8,
			EnvironmentSpecularScale = 0.5,
			ShadowSoftness = 0.25,
			ExposureCompensation = 0.1,
			GlobalShadows = true,
			FogEnd = 100000,
		},
		sky = { SunAngularSize = 14, MoonAngularSize = 9, StarCount = 5000, CelestialBodiesShown = true },
		atmosphere = {
			Density = 0.32,
			Offset = 0.1,
			Color = Color3.fromRGB(96, 110, 160),
			Decay = Color3.fromRGB(40, 40, 80),
			Glare = 0,
			Haze = 1.4,
		},
		grade = { Brightness = 0.02, Contrast = 0.12, Saturation = -0.05, TintColor = Color3.fromRGB(236, 238, 255) },
		bloom = { Intensity = 0.7, Size = 28, Threshold = 1.3 },
		sunRays = { Intensity = 0, Spread = 0.55 },
	},
}

local function effect(class, name, props)
	local e = Lighting:FindFirstChild(name)
	if not (e and e:IsA(class)) then
		if e then
			e:Destroy()
		end
		e = Instance.new(class)
		e.Name = name
		e.Parent = Lighting
	end
	for k, v in props do
		e[k] = v
	end
	return e
end

TrainingLighting.current = "Maghrib"

function TrainingLighting.apply(name)
	local preset = TrainingLighting.Presets[name] or TrainingLighting.Presets.Maghrib
	TrainingLighting.current = if TrainingLighting.Presets[name] then name else "Maghrib"
	for k, v in preset.lighting do
		Lighting[k] = v
	end
	effect("Sky", "KafuSky", preset.sky)
	effect("Atmosphere", "KafuAtmosphere", preset.atmosphere)
	effect("ColorCorrectionEffect", "KafuGrade", preset.grade)
	effect("BloomEffect", "KafuBloom", preset.bloom)
	effect("SunRaysEffect", "KafuSunRays", preset.sunRays)
end

return TrainingLighting
