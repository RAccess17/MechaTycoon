--!strict
-- The common base (docs/economia.md, "La base"; docs/direccion-arte.md, "Base común"). The map
-- itself (hangar hall, yard, deploy pad) lives in the published place, in Workspace.Base; the
-- one bay model lives in assets/ and BayService clones it onto each of the place's bay slots
-- (RAccess17 chose a cloned model over a Roblox Package on 2026-12-21: it stays in Git).

local Base = {}

-- In the place: Workspace.Base holds the map, a Folder SLOTS with BAY_COUNT anchored marker
-- parts named Bahia_01 to Bahia_06 (each one's CFrame is where a bay's floor center goes, its
-- front facing the yard), and the deploy pad part DEPLOY_PAD.
Base.FOLDER = "Base"
Base.SLOTS = "Bahias"
Base.BAY_COUNT = 6
Base.DEPLOY_PAD = "Despliegue"

-- The bay model (ReplicatedStorage/Assets/Base/Bay). Its pivot is the floor center at the open
-- front. On its Root: the Attachments SHOWCASE (where the owner's Frame stands) and SPAWN (where
-- the owner appears on foot), the flat part NUMBER (the stenciled bay number on the floor) and
-- the part PLATE (the owner's name plate by the opening).
Base.BAY_ASSET = "Base/Bay"
Base.SHOWCASE = "Vitrina"
Base.SPAWN = "Spawn_Operador"
Base.NUMBER = "Numero"
Base.PLATE = "Placa"

-- Station labels on the prompts: inventory code and name (docs/ui-ux.md, "Avisos de
-- interacción").
Base.DEPLOY_CODE = "DSP-01"
Base.DEPLOY_NAME = "DESPLIEGUE"
Base.DEPLOY_ACTION = "DESPLEGAR"
Base.DEPLOY_HOLD = 0.6 -- seconds held, like FABRICAR in the Workshop

-- The Workshop: its sign in the map (a part named WORKSHOP_SIGN) marks where the prompt stands.
Base.WORKSHOP_SIGN = "TallerCartel"
Base.WORKSHOP_PROMPT = "WorkshopPrompt"
Base.WORKSHOP_PROMPT_HEIGHT = 4
Base.WORKSHOP_REACH = 20 -- studs
Base.WORKSHOP_CODE = "TLR-01"
Base.WORKSHOP_NAME = "TALLER"
Base.WORKSHOP_ACTION = "ABRIR"

-- Stencils painted in the world, in the art palette (docs/direccion-arte.md): amarillo de obra
-- on the floor, steel-gray plate with light text.
Base.STENCIL_FONT = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
Base.STENCIL_COLOR = Color3.fromHex("D9A43A")
Base.PLATE_FONT = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
Base.PLATE_COLOR = Color3.fromHex("C9CED2")

-- "BAHÍA 03"
function Base.bayLabel(index: number): string
	return string.format("BAHÍA %02d", index)
end

return table.freeze(Base)
