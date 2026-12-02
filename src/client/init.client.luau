-- KAFU client entry point.

local AbilityInfoUI = require(script.AbilityInfoUI)
local BarrierView = require(script.BarrierView)
local ClientState = require(script.ClientState)
local Effects = require(script.Effects)
local HeroSelectUI = require(script.HeroSelectUI)
local HUD = require(script.HUD)
local InputController = require(script.InputController)
local KillFeed = require(script.KillFeed)
local MapFX = require(script.MapFX)
local MeleeFeel = require(script.MeleeFeel)
local Nameplates = require(script.Nameplates)
local ScopeUI = require(script.ScopeUI)

ClientState.start()
Effects.start()
MeleeFeel.start()
HUD.start()
KillFeed.start()
MapFX.start()
Nameplates.start()
HeroSelectUI.start()
AbilityInfoUI.start()
ScopeUI.start()
BarrierView.start()

InputController.start({
	isMenuOpen = HeroSelectUI.isOpen,
	onToggleInfo = AbilityInfoUI.toggle,
	onChangeHero = function()
		if HeroSelectUI.isOpen() then
			HeroSelectUI.close()
		else
			HeroSelectUI.open()
		end
	end,
})
