--!strict
-- What the cockpit HUD shows about the player's own Frame, as a Charm atom: Integrity, the
-- weapon's magazine and reload, the dash charges and the abilities. HudController copies it every frame from
-- the attributes on the Frame and the Player (the server's, and this client's prediction of the
-- simulation); the UI only draws it. nil while the player has no Frame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)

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
	spread: number, -- degrees, radius of the weapon's cone
	cone: boolean, -- a shotgun: its reticle draws the cone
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
	meleeReady: number, -- 0 just used to 1 ready
	modules: string, -- this mission's, as Logic/Modules writes them
}

-- Recharges take many seconds: the HUD redraws at each of these steps, not on every frame.
FrameStatus.READY_STEPS = 24

FrameStatus.status = Charm.atom(nil :: Status?)

local function same(a: Status?, b: Status?): boolean
	if a == nil or b == nil then
		return a == b
	end
	for key, value in a :: any do
		if (b :: any)[key] ~= value then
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
end

return FrameStatus
