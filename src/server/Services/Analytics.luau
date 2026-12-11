--!strict
-- The one place that talks to AnalyticsService, so event names and currencies stay consistent.
-- Events from Studio playtests are not recorded; check them in the Creator Dashboard after publishing.
--
-- Currency: "Coins" = carried coins + the coin bank at home (moving coins between the two is not
-- an economy event). Onboarding steps and the goal tracker live in Goals.luau.

local AnalyticsService = game:GetService("AnalyticsService")

local Analytics = {}

local FIELD1 = Enum.AnalyticsCustomFieldKeys.CustomField01.Name
local FIELD2 = Enum.AnalyticsCustomFieldKeys.CustomField02.Name

-- Builds custom fields from up to two "Key - Value" strings.
function Analytics.Fields(a: string?, b: string?): { [string]: string }?
	if not a then
		return nil
	end
	local fields = { [FIELD1] = a }
	if b then
		fields[FIELD2] = b
	end
	return fields
end

local function safe(fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("Analytics:", err)
	end
end

-- Coins a player earned. sku names the source ("Begging", "BukasPinto", "Scavenging").
function Analytics.CoinSource(player: Player, amount: number, balance: number, sku: string)
	if amount <= 0 then
		return
	end
	safe(function()
		AnalyticsService:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Source,
			"Coins",
			amount,
			balance,
			Enum.AnalyticsEconomyTransactionType.Gameplay.Name,
			sku
		)
	end)
end

-- Coins a player spent. sku names what they bought ("Food_Pandesal", "CoinHolder_3", "Box_Kalye").
function Analytics.CoinSink(player: Player, amount: number, balance: number, sku: string, transactionType: string?)
	if amount <= 0 then
		return
	end
	safe(function()
		AnalyticsService:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Sink,
			"Coins",
			amount,
			balance,
			transactionType or Enum.AnalyticsEconomyTransactionType.Shop.Name,
			sku
		)
	end)
end

function Analytics.OnboardingStep(player: Player, step: number, name: string)
	safe(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
end

function Analytics.Custom(player: Player, eventName: string, value: number?, fields: { [string]: string }?)
	safe(function()
		AnalyticsService:LogCustomEvent(player, eventName, value or 1, fields)
	end)
end

return Analytics
