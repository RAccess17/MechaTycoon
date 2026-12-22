--!strict
-- What the sensors see this frame (SensorController), in real screen pixels. Plain tables rewritten
-- every frame, not atoms: the HUD reads them through its clock, so nothing re-renders.

local SensorState = {}

export type Box = {
	x: number, -- its center
	y: number,
	half: Vector2,
	hull: number, -- 0 to 1
	shield: number?, -- 0 to 1; nil for what has none
	aimed: boolean, -- the crosshair is on it
	name: string,
	track: string, -- "TRK-014 · 142 ST"
}
export type Ally = { x: number, y: number, name: string }
export type Smudge = { x: number, y: number, turn: number, strength: number }
export type Dot = { x: number, y: number, kind: "Enemy" | "Elite" | "Ally" | "Relay" | "Station" }

SensorState.MAX_BOXES = 8
SensorState.MAX_ALLIES = 4
SensorState.MAX_SMUDGES = 4
SensorState.MAX_DOTS = 28

SensorState.boxes = {} :: { Box }
SensorState.allies = {} :: { Ally }
SensorState.smudges = {} :: { Smudge }
SensorState.dots = {} :: { Dot }
SensorState.heading = 0 -- radians the pilot looks to, 0 north, clockwise

return SensorState
