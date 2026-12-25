--!strict
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")
local TestKit = require("./TestKit")
local Transaction = require("../src/shared/Logic/Transaction")

local test, equal = TestKit.test, TestKit.equal

local function profileWith(credits: number, isotopes: number): ProfileSchema.Profile
	local profile = ProfileSchema.new()
	profile.credits = credits
	profile.isotopes = isotopes
	return profile
end

test("gains and spends update the balances", function()
	local profile = profileWith(1000, 10)
	local ok = Transaction.apply(profile, { credits = -300, isotopes = 5 })
	equal(ok, true, "ok")
	equal(profile.credits, 700, "credits")
	equal(profile.isotopes, 15, "isotopes")
end)

test("spending exactly the balance is allowed", function()
	local profile = profileWith(3000, 0)
	equal((Transaction.apply(profile, { credits = -3000 })), true, "ok")
	equal(profile.credits, 0, "credits")
end)

test("overspending fails and changes nothing", function()
	local profile = profileWith(2999, 0)
	local ok, reason = Transaction.apply(profile, { credits = -3000, parts = { "shotgun_heavy" } })
	equal(ok, false, "ok")
	equal(string.find(reason or "", "not enough credits", 1, true) ~= nil, true, "reason")
	equal(profile.credits, 2999, "credits untouched")
	equal(profile.parts.shotgun_heavy, nil, "part not granted")
end)

test("fabricating charges and grants in one step", function()
	local profile = profileWith(5000, 0)
	profile.blueprints.shotgun_heavy = true
	local ok = Transaction.apply(profile, { credits = -3000, parts = { "shotgun_heavy" } })
	equal(ok, true, "ok")
	equal(profile.credits, 2000, "credits")
	equal(profile.parts.shotgun_heavy, true, "part")
end)

test("granting an owned part fails and refunds nothing", function()
	local profile = profileWith(5000, 0)
	local ok = Transaction.apply(profile, { credits = -3000, parts = { "rifle_assault_kestrel" } })
	equal(ok, false, "ok")
	equal(profile.credits, 5000, "credits untouched")
end)

test("granting the same blueprint twice in one change fails", function()
	local profile = profileWith(0, 0)
	local ok = Transaction.apply(profile, { blueprints = { "sys_turbo", "sys_turbo" } })
	equal(ok, false, "ok")
	equal(profile.blueprints.sys_turbo, nil, "not granted")
end)

test("fractional, NaN and infinite deltas are rejected", function()
	for _, delta in { 0.5, 0 / 0, math.huge, -math.huge } do
		local profile = profileWith(1000, 0)
		local ok = Transaction.apply(profile, { credits = delta })
		equal(ok, false, `delta {delta}`)
		equal(profile.credits, 1000, `credits untouched for {delta}`)
	end
end)

test("missions and experience add up; threat is set, and threat never goes down", function()
	local profile = profileWith(0, 0)
	profile.rank.xp = 300
	equal((Transaction.apply(profile, { missions = 1, xp = 200, threat = 2 })), true, "ok")
	equal(profile.missions, 1, "missions")
	equal(profile.rank.xp, 500, "experience")
	equal(profile.threat, 2, "threat")
	equal((Transaction.apply(profile, { credits = 10, threat = 1 })), false, "lower threat")
	equal((Transaction.apply(profile, { credits = 10, xp = -1 })), false, "negative experience")
	equal(profile.credits, 0, "credits untouched")
end)

test("an empty change succeeds and changes nothing", function()
	local profile = profileWith(100, 1)
	equal((Transaction.apply(profile, {})), true, "ok")
	equal(profile.credits, 100, "credits")
	equal(profile.isotopes, 1, "isotopes")
end)

TestKit.finish()
