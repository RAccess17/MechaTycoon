--!strict
-- How far each arm joint turns (docs/direccion-arte.md, "Armas a dos manos"; decided by
-- RAccess17 on 2026-12-17): 7 degrees of freedom from shoulder to wrist with a person's range
-- of motion, in degrees. Angles are measured from the neutral pose the arm models are saved in:
-- the arm hanging straight down from its shoulder mount, elbow straight, palm toward the thigh,
-- thumb forward. Logic/ArmJoints reads them; ArmPose keeps every pose inside them.

local ArmLimits = {}

-- Ball joint, 3 DoF. The upper arm's direction is an elevation (how far it is raised off
-- hanging) in a plane (0 out to the side, 90 straight ahead, -90 straight back); the third DoF
-- turns it about its own length (internal rotation turns the forearm toward the body).
ArmLimits.SHOULDER = table.freeze({
	flexion = 180, -- raised straight ahead
	abduction = 180, -- raised out to the side
	extension = 60, -- raised straight back
	-- How far past straight ahead the arm crosses the chest (horizontal adduction), and how
	-- far past straight back it reaches behind the body.
	across = 45,
	behind = 30,
	-- Below this elevation the arm only hangs a little off the body: any plane is fine.
	free = 30,
	internal = 70,
	external = 90,
})

-- Hinge, 1 DoF: it only bends, never past straight and never turns.
ArmLimits.ELBOW = table.freeze({
	flexion = 145,
})

-- 3 DoF, as an industrial arm's wrist: a collar that turns the hand about the forearm
-- (pronation turns the palm down from the thigh) and a joint that bends it toward the palm
-- (flexion) or the back of the hand (extension), and toward the thumb (radial) or the little
-- finger (ulnar). The forearm itself never turns.
ArmLimits.WRIST = table.freeze({
	pronation = 80,
	supination = 80,
	flexion = 70,
	extension = 70,
	radial = 20,
	ulnar = 30,
})

-- The shoulder girdle (decided by RAccess17 on 2026-12-17): the collarbone and shoulder blade
-- carry the shoulder joint and its pauldron. They turn about a pivot near the middle of the
-- torso, `pivot` studs in from the shoulder mount, and follow the arm instead of being driven
-- on their own, as a person's do: they lift by `rhythm` of every degree the arm is raised past
-- `liftFrom` (about a third, the scapulohumeral rhythm), up to `lift`; they swing the shoulder
-- forward by `rhythm` of every degree the arm reaches across past `protractFrom` (plane, 90 is
-- straight ahead), up to `protraction`, and back by as much for an arm reaching behind, up to
-- `retraction`. Both swings scale with how far the arm is raised off hanging.
ArmLimits.GIRDLE = table.freeze({
	pivot = 3.6,
	rhythm = 1 / 3,
	liftFrom = 30,
	lift = 25,
	protractFrom = 45,
	protraction = 20,
	retraction = 15,
})

-- Which way an elbow prefers to point when the joint limits leave it a choice (studs, in the
-- shoulder mount's space: outward from the body, down and back): out and down, as a person's.
ArmLimits.ELBOW_POLE = table.freeze({ outward = 0.6, down = 1, back = 0.4 })

return ArmLimits
