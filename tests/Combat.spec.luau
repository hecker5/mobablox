-- Unit tests for the pure combat math (src/shared/Combat.luau).
-- Run with: lune run tests/Combat.spec.luau

local process = require("@lune/process")
local Combat = require("../src/shared/Combat")

local passed, failed = 0, 0

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("  ✓ " .. name)
	else
		failed += 1
		print("  ✗ " .. name .. "\n      " .. tostring(err))
	end
end

local function near(actual: number, expected: number, label: string?)
	if math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function equal(actual, expected, label: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

local RULES = { teams = { "Gold", "Teal" }, captureTime = 10, scoreRate = 1 }

local function run(state, counts, seconds)
	local dt = 0.1
	for _ = 1, math.floor(seconds / dt + 0.5) do
		Combat.stepCapture(state, counts, dt, RULES)
	end
end

print("Combat")

test("falloff keeps full damage before the start distance", function()
	near(Combat.falloff(100, 10, 20, 60, 0.5), 100)
end)

test("falloff is linear between start and end", function()
	near(Combat.falloff(100, 40, 20, 60, 0.5), 75)
end)

test("falloff clamps to the minimum after the end distance", function()
	near(Combat.falloff(100, 90, 20, 60, 0.5), 50)
end)

test("falloff without distances does nothing", function()
	near(Combat.falloff(100, 500), 100)
end)

test("overshield absorbs damage first", function()
	local health, overshield, lost, absorbed = Combat.computeDamage(200, 50, 80)
	near(health, 170, "health")
	near(overshield, 0, "overshield")
	near(lost, 30, "lost")
	near(absorbed, 50, "absorbed")
end)

test("damage reduction lowers damage", function()
	local health = Combat.computeDamage(200, 0, 100, { damageReduction = 0.5 })
	near(health, 150)
end)

test("damage reduction is capped at 95%", function()
	local health = Combat.computeDamage(200, 0, 100, { damageReduction = 2 })
	near(health, 195)
end)

test("mark increases damage taken", function()
	local health = Combat.computeDamage(200, 0, 100, { damageTakenMult = 1.2 })
	near(health, 80)
end)

test("invulnerable takes no damage", function()
	local health, _, lost = Combat.computeDamage(200, 0, 100, { invulnerable = true })
	near(health, 200)
	near(lost, 0)
end)

test("overkill only removes remaining health", function()
	local health, _, lost = Combat.computeDamage(30, 0, 100)
	near(health, 0)
	near(lost, 30)
end)

test("healing caps at max health", function()
	local health, healed = Combat.computeHeal(90, 100, 50)
	near(health, 100)
	near(healed, 10)
end)

test("dead units cannot be healed", function()
	local health, healed = Combat.computeHeal(0, 100, 50)
	near(health, 0)
	near(healed, 0)
end)

test("ult charge scales with cost and caps at 100", function()
	near(Combat.addUlt(0, 500, 2000), 25)
	near(Combat.addUlt(90, 5000, 2000), 100)
end)

test("charged shot multiplier interpolates", function()
	near(Combat.chargeMult(0.6, 1.2, 0.5, 1), 0.75)
	near(Combat.chargeMult(5, 1.2, 0.5, 1), 1)
end)

test("one team alone captures the neutral point", function()
	local state = Combat.newCaptureState("Gold", "Teal")
	run(state, { Gold = 1 }, 10.5)
	equal(state.owner, "Gold", "owner")
end)

test("contested point does not progress", function()
	local state = Combat.newCaptureState("Gold", "Teal")
	run(state, { Gold = 1 }, 5)
	local before = state.progress
	run(state, { Gold = 2, Teal = 1 }, 5)
	near(state.progress, before, "progress")
	equal(state.contested, true, "contested")
	equal(state.owner, nil, "owner")
end)

test("owner scores while holding the point", function()
	local state = Combat.newCaptureState("Gold", "Teal")
	run(state, { Gold = 1 }, 10.5)
	run(state, {}, 50)
	if state.scores.Gold < 49 or state.scores.Gold > 51.5 then
		error("expected about 50%, got " .. state.scores.Gold)
	end
end)

test("enemies on the point stop the owner from winning (overtime)", function()
	local state = Combat.newCaptureState("Gold", "Teal")
	state.owner = "Gold"
	state.scores.Gold = 98.5
	run(state, { Gold = 1, Teal = 1 }, 5)
	near(state.scores.Gold, 99, "capped score")
	equal(Combat.winner(state), nil, "winner while contested")
	run(state, { Gold = 1 }, 2)
	equal(Combat.winner(state), "Gold", "winner after clearing the point")
end)

test("the other team must undo capture progress first", function()
	local state = Combat.newCaptureState("Gold", "Teal")
	run(state, { Teal = 1 }, 5) -- Teal at ~50%
	equal(state.capturingTeam, "Teal")
	run(state, { Gold = 1 }, 5) -- Gold removes Teal's progress
	equal(state.owner, nil, "owner")
	run(state, { Gold = 1 }, 10.5)
	equal(state.owner, "Gold", "owner")
end)

test("the enemy can take the point from the owner", function()
	local state = Combat.newCaptureState("Gold", "Teal")
	state.owner = "Gold"
	run(state, { Teal = 1 }, 10.5)
	equal(state.owner, "Teal")
end)

test("mvp score rewards kills, damage and healing", function()
	local fragger = Combat.mvpScore({ kills = 5, deaths = 2, damage = 30000, heal = 0 })
	local healer = Combat.mvpScore({ kills = 0, deaths = 1, damage = 2000, heal = 20000 })
	equal(fragger > healer, true)
end)

print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then
	process.exit(1)
end
