--!strict
-- UI Labs story: the global menu on foot, in a mission and in another zone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GlobalMenu = require(script.Parent.GlobalMenu)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

local function nothing() end

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { onFoot = true, inMission = false, inMatch = false },
	story = function(props: { controls: { onFoot: boolean, inMission: boolean, inMatch: boolean } })
		return React.createElement(GlobalMenu, {
			onFoot = props.controls.onFoot,
			inMission = props.controls.inMission,
			inMatch = props.controls.inMatch,
			onDeploy = nothing,
			onArena = nothing,
			onSettings = nothing,
			onAbandon = nothing,
			onClose = nothing,
		})
	end,
}
