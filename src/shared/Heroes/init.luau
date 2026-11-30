-- Hero registry. Each child ModuleScript returns one hero definition.
--
-- Ability slots: Primary (LMB), Secondary (RMB), Mobility (Shift), Ability (E), Ultimate (Q)
-- Ability input modes:
--   "press"  : one use per key press
--   "repeat" : fires repeatedly while held, at the ability cooldown rate
--   "hold"   : active while held (begin/end)

local Heroes = {}

Heroes.Slots = { "Primary", "Secondary", "Mobility", "Ability", "Ultimate" }
Heroes.SlotKeys = {
	Primary = "LMB",
	Secondary = "RMB",
	Mobility = "Shift",
	Ability = "E",
	Ultimate = "Q",
}
Heroes.Roles = { "Tank", "Damage", "Support" }
Heroes.RoleNames = {
	Tank = "تانك",
	Damage = "دمج",
	Support = "هيلر",
}

local byId = {}
local ordered = {}

for _, child in script:GetChildren() do
	if child:IsA("ModuleScript") then
		local hero = require(child)
		byId[hero.id] = hero
		table.insert(ordered, hero)
	end
end

local roleOrder = { Tank = 1, Damage = 2, Support = 3 }
table.sort(ordered, function(a, b)
	if a.role ~= b.role then
		return roleOrder[a.role] < roleOrder[b.role]
	end
	return (a.order or 0) < (b.order or 0)
end)

function Heroes.get(id: string?)
	if id == nil then
		return nil
	end
	return byId[id]
end

function Heroes.list()
	return ordered
end

-- Returns the ability definition for a slot, taking weapon modes into account.
function Heroes.getAbility(hero, slot: string, mode: string?)
	if not hero then
		return nil
	end
	if mode and hero.modeAbilities and hero.modeAbilities[mode] and hero.modeAbilities[mode][slot] then
		return hero.modeAbilities[mode][slot]
	end
	return hero.abilities[slot]
end

return Heroes
