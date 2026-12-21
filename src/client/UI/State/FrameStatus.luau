--!strict
-- What the cockpit HUD shows about the player's own Frame, as a Charm atom: Integrity, the
-- weapon's magazine and reload, and the dash charges. HudController copies it every frame from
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
	charges: number,
	chargesMax: number,
	recharge: number, -- seconds toward the next charge
	rechargeTime: number,
}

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
