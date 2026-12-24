--!strict
-- What the cockpit HUD shows about the player's own Frame, as a Charm atom: Integrity, the
-- weapon's magazine and reload, the dash charges and the abilities. HudController copies it every frame from
-- the attributes on the Frame and the Player (the server's, and this client's prediction of the
-- simulation); the UI only draws it. nil while the player has no Frame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)

local FrameStatus = {}

export type Status = {
	integrity: number, -- the hull
	integrityMax: number,
	shield: number,
	shieldMax: number,
	weaponName: string,
	ammo: number,
	magazine: number,
	reload: number, -- seconds of reload left; 0 when not reloading
	reloadTime: number,
	cone: boolean, -- a shotgun: its reticle draws the cone
	atEase: boolean, -- the weapon is down for the camera: no reticle
	charges: number,
	chargesMax: number,
	recharge: number, -- seconds toward the next charge
	rechargeTime: number,
	tacticalId: string,
	tacticalReady: number, -- 0 just used to 1 ready, in steps of READY_STEPS
	tacticalActive: boolean, -- an energy shield or a camouflage is up: `tacticalReady` is then what is left of it
	tacticalBlocked: boolean, -- waiting out the stabilization after a run-dash
	shoulderId: string,
	shoulderReady: number,
	shoulderCharging: boolean,
	modules: string, -- this mission's, as Logic/Modules writes them
}

-- Recharges take many seconds: the HUD redraws at each of these steps, not on every frame.
FrameStatus.READY_STEPS = 24

FrameStatus.status = Charm.atom(nil :: Status?)

-- What the HUD's layout needs of it, which changes a few times in a whole fight. The HUD's root reads only
-- this one: `status` moves on almost every frame of combat, and each panel that draws it reads it by itself
-- (Components/FramePanels).
export type Outline = {
	critical: boolean, -- the hull is about to go
	cone: boolean,
	atEase: boolean,
	modules: string,
}

FrameStatus.outline = Charm.atom(nil :: Outline?)

local function same(a: any, b: any): boolean
	if a == nil or b == nil then
		return a == b
	end
	for key, value in a do
		if b[key] ~= value then
			return false
		end
	end
	return true
end

-- Only a change reaches the atom, so the HUD does not redraw on frames where nothing moved.
function FrameStatus.set(status: Status?)
	if not same(FrameStatus.status(), status) then
		FrameStatus.status(status)
	end
	local outline: Outline? = status
		and {
			critical = status.integrity > 0 and status.integrity <= status.integrityMax * GameFeel.CRITICAL_SHARE,
			cone = status.cone,
			atEase = status.atEase,
			modules = status.modules,
		}
	if not same(FrameStatus.outline(), outline) then
		FrameStatus.outline(outline)
	end
end

return FrameStatus
