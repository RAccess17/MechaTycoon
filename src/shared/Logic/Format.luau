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

-- 12500 -> "12.500" (Spanish thousands separator).
function Format.thousands(value: number): string
	local digits = tostring(math.floor(math.max(value, 0)))
	local formatted = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1.")))
	return (string.gsub(formatted, "^%.", ""))
end

return Format
