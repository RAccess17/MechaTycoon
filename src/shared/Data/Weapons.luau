--!strict
-- Weapon stats by part id (docs/combate-controles.md, "Armas, daño, habilidades y despliegue").
-- Values chosen by RAccess17 on 2026-12-14 for the PvP TTK target (7 to 9 s against a Medium
-- chassis, front torso): 67 shots = 6.6 s of fire plus one 2 s reload = 8.6 s.

export type Weapon = {
	damage: number, -- per shot, before range falloff and zone multiplier
	fireRate: number, -- shots per second while the trigger is held
	magazine: number,
	reloadTime: number, -- seconds
	falloffStart: number, -- studs: full damage up to here
	falloffEnd: number, -- studs: minimum damage from here on
	falloffMin: number, -- damage multiplier at falloffEnd
	maxRange: number, -- studs: the server rejects hits farther than this
	spread: number, -- degrees, radius of the cone around the crosshair
	recoil: Recoil, -- visual only: never changes where the shot goes
}

-- Recoil (docs/direccion-arte.md, "Reglas de peso"), drawn by the clients with Logic/Recoil.
-- The camera only moves along its view and rolls, so aim, spread and the server's checks are
-- untouched.
export type Recoil = {
	read kickBack: number, -- studs the weapon slides back along its barrel
	read kickPitch: number, -- degrees the muzzle rises
	read cameraPush: number, -- studs the cockpit camera is pushed back
	read cameraRoll: number, -- degrees the cockpit camera rolls, alternating side each shot
	read recover: number, -- seconds until the weapon is back at rest
}

local Weapons: { [string]: Weapon } = {
	rifle_assault_kestrel = {
		damage = 60,
		fireRate = 10,
		magazine = 40,
		reloadTime = 2,
		falloffStart = 120,
		falloffEnd = 300,
		falloffMin = 0.6,
		maxRange = 300,
		spread = 0.6,
		recoil = table.freeze({
			kickBack = 0.45,
			kickPitch = 3,
			cameraPush = 0.08,
			cameraRoll = 0.35,
			recover = 0.15,
		}),
	},
}

for _, weapon in Weapons do
	table.freeze(weapon)
end

return table.freeze(Weapons)
