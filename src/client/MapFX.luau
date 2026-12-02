--!nocheck
-- Map ambience on the client: fire lights (tag "KafuFlame") flicker softly.
-- Each light keeps its own phase; only lights near the camera are animated.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local MapFX = {}

local NEAR = 160 -- studs; farther fires keep their base brightness

function MapFX.start()
	local lights = {}
	local function add(light)
		lights[light] = {
			base = light:GetAttribute("BaseBrightness") or light.Brightness,
			range = light.Range,
			seed = math.random() * 100,
		}
	end
	for _, light in CollectionService:GetTagged("KafuFlame") do
		add(light)
	end
	CollectionService:GetInstanceAddedSignal("KafuFlame"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("KafuFlame"):Connect(function(light)
		lights[light] = nil
	end)

	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local camPos = cam.CFrame.Position
		local t = os.clock()
		for light, info in lights do
			local parent = light.Parent
			local pos = parent and (parent:IsA("Attachment") and parent.WorldPosition or parent:IsA("BasePart") and parent.Position)
			if pos and (pos - camPos).Magnitude < NEAR then
				-- two slow waves + a little noise: a calm fire, not a strobe
				local n = math.noise(t * 2.3, info.seed) * 0.6 + math.sin(t * 7.1 + info.seed) * 0.25
				light.Brightness = info.base * (1 + n * 0.22)
				light.Range = info.range * (1 + n * 0.05)
			end
		end
	end)
end

return MapFX
