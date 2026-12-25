--!strict
-- What the HUD shows on foot in the base, as Charm atoms. HudController copies the wallet
-- (ProfileState) and the bay (an attribute BayService writes) every frame;
-- StationPromptController keeps the prompt of the station the player stands at. The UI only
-- draws them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)

local BaseStatus = {}

export type Wallet = { bay: number?, credits: number, isotopes: number, xp: number }

export type Prompt = {
	prompt: ProximityPrompt,
	objectText: string,
	actionText: string,
	keyLabel: string?, -- nil with touch
	holdDuration: number,
	holdStartedAt: number?, -- os.clock() when the hold began, nil while not held
}

-- On foot (the Character is the avatar, not a Frame).
BaseStatus.onFoot = Charm.atom(false)
BaseStatus.wallet = Charm.atom({ bay = nil, credits = 0, isotopes = 0, xp = 0 } :: Wallet)
BaseStatus.prompt = Charm.atom(nil :: Prompt?)

function BaseStatus.setWallet(wallet: Wallet)
	local old = BaseStatus.wallet()
	if
		old.bay ~= wallet.bay
		or old.credits ~= wallet.credits
		or old.isotopes ~= wallet.isotopes
		or old.xp ~= wallet.xp
	then
		BaseStatus.wallet(wallet)
	end
end

return BaseStatus
