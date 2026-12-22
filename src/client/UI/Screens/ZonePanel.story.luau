--!strict
-- UI Labs story: the zone panel in the development room and in the arena. Controls: which one, how
-- many bots and their mode.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local ZonePanel = require(script.Parent.ZonePanel)

local function nothing() end

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { devRoom = true, bots = 2, mode = "Fight", aids = true },
	story = function(props: { controls: { devRoom: boolean, bots: number, mode: string, aids: boolean } })
		local c = props.controls
		return React.createElement(ZonePanel, {
			title = if c.devRoom then "SALA DE PRUEBAS" else "ARENA PVP",
			room = if c.devRoom
				then {
					bots = c.bots,
					mode = c.mode :: any,
					invulnerable = c.aids,
					noCooldown = false,
					botsInvulnerable = false,
				}
				else nil,
			chassis = "chassis_medium_osric",
			weapon = "rifle_assault_kestrel",
			shoulder = "sh_microrockets",
			system = "sys_turbo",
			boxes = c.aids,
			log = false,
			onChassis = nothing,
			onWeapon = nothing,
			onShoulder = nothing,
			onSystem = nothing,
			onAddBot = nothing,
			onClearBots = nothing,
			onMode = nothing,
			onEquip = nothing,
			onAid = nothing,
			onLeave = nothing,
			onClose = nothing,
		})
	end,
}
