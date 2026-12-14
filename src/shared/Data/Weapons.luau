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
	},
}

for _, weapon in Weapons do
	table.freeze(weapon)
end

return table.freeze(Weapons)
