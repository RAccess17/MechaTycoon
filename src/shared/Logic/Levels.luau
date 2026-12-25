--!strict
-- The rules of the Operator's levels (Data/Levels; docs/economia.md, "Niveles"). Only the total experience
-- counts: the level comes from it. Pure functions, tested with Lune (tests/Levels.spec.luau).

local Levels = require("../Data/Levels")

local Rules = {}

-- Total experience level `level` takes.
function Rules.needs(level: number): number
	if level <= 1 then
		return 0
	end
	local listed = Levels.LIST[level]
	return if listed then listed.xp else Levels.LIST[Levels.LAST].xp + (level - Levels.LAST) * Levels.EXTRA
end

-- The level `xp` in all gives.
function Rules.at(xp: number): number
	local last = Rules.needs(Levels.LAST)
	if xp >= last then
		return Levels.LAST + math.floor((xp - last) / Levels.EXTRA)
	end
	local level = 1
	while xp >= Rules.needs(level + 1) do
		level += 1
	end
	return level
end

export type Progress = { level: number, into: number, span: number }

-- How far `xp` is into its level: `into` of the `span` the next one takes.
function Rules.progress(xp: number): Progress
	local level = Rules.at(xp)
	local from = Rules.needs(level)
	return { level = level, into = xp - from, span = Rules.needs(level + 1) - from }
end

-- The level that opens a part's blueprint, or nil if none does.
function Rules.opens(partId: string): number?
	for level, entry in Levels.LIST do
		if entry.blueprint == partId then
			return level
		end
	end
	return nil
end

-- What the levels between `before` and `after` experience give: their blueprints, and Isotopes for those with
-- none left to give.
function Rules.rewards(before: number, after: number, owned: { [string]: true }): ({ string }, number)
	local blueprints: { string }, isotopes = {}, 0
	for level = Rules.at(before) + 1, Rules.at(after) do
		local listed = Levels.LIST[level]
		if listed and not owned[listed.blueprint] then
			table.insert(blueprints, listed.blueprint)
		else
			isotopes += Levels.ISOTOPES
		end
	end
	return blueprints, isotopes
end

-- The experience an Operator from before the levels starts with: the highest level whose blueprints, and all
-- those under it, they had already won.
function Rules.earned(owned: { [string]: true }): number
	local level = 1
	while Levels.LIST[level + 1] and owned[Levels.LIST[level + 1].blueprint] do
		level += 1
	end
	return Rules.needs(level)
end

return Rules
