--!strict
-- Text the player reads, in Spanish. Pure functions, tested with Lune (tests/Format.spec.luau).

local Format = {}

local ACCENTED: { [string]: string } = {
	["á"] = "Á",
	["é"] = "É",
	["í"] = "Í",
	["ó"] = "Ó",
	["ú"] = "Ú",
	["ü"] = "Ü",
	["ñ"] = "Ñ",
}

-- string.upper leaves accented letters lower case.
function Format.upper(text: string): string
	return (string.gsub(string.upper(text), "[\194-\244][\128-\191]*", ACCENTED))
end

-- The threat levels.
local ROMAN = { "I", "II", "III", "IV", "V" }
function Format.roman(value: number): string
	return ROMAN[value] or tostring(value)
end

-- 12500 -> "12.500" (Spanish thousands separator).
function Format.thousands(value: number): string
	local digits = tostring(math.floor(math.max(value, 0)))
	local formatted = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1.")))
	return (string.gsub(formatted, "^%.", ""))
end

-- Roblox's own scale (RAccess17, 2026-12-23). Only what the player reads is in meters: the data and the
-- rules stay in studs.
Format.METERS_PER_STUD = 0.28

function Format.meters(studs: number): number
	return studs * Format.METERS_PER_STUD
end

return Format
