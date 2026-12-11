--!strict
-- Temporary rarity effects for held items until each item has its own model and aura.
-- Higher rarities glow brighter and give off more sparkles; Mythic is tagged so the client cycles it
-- through the rainbow (Effects.client.luau).

local Items = require(script.Parent.GameData.Items)

local RarityGlow = {}

RarityGlow.RainbowTag = "RainbowGlow"

type Style = { Light: number, Range: number, Sparkles: number, Neon: boolean }

local STYLES: { [string]: Style } = {
	Common = { Light = 0, Range = 0, Sparkles = 0, Neon = false },
	Uncommon = { Light = 0.6, Range = 6, Sparkles = 0, Neon = false },
	Rare = { Light = 1, Range = 8, Sparkles = 3, Neon = false },
	Epic = { Light = 1.5, Range = 10, Sparkles = 6, Neon = true },
	Legendary = { Light = 2, Range = 12, Sparkles = 12, Neon = true },
	Mythic = { Light = 2.5, Range = 14, Sparkles = 20, Neon = true },
}

-- Adds the glow for `rarity` to `part`. `trim` (optional) is a part that turns Neon at Epic and above,
-- so the item itself keeps its normal material.
function RarityGlow.Apply(part: BasePart, rarity: string, trim: BasePart?)
	local style = STYLES[rarity]
	local info = Items.Rarities[rarity]
	if not style or not info or style.Light == 0 then
		return
	end
	local light = Instance.new("PointLight")
	light.Name = "RarityLight"
	light.Color = info.Color
	light.Brightness = style.Light
	light.Range = style.Range
	light.Shadows = false
	light.Parent = part

	if style.Sparkles > 0 then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "RaritySparkles"
		sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkles.Color = ColorSequence.new(info.Color)
		sparkles.LightEmission = 1
		sparkles.Rate = style.Sparkles
		sparkles.Lifetime = NumberRange.new(0.6, 1.2)
		sparkles.Speed = NumberRange.new(0.3, 0.8)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkles.Transparency = NumberSequence.new(0.2, 1)
		sparkles.Parent = part
	end

	if trim and style.Neon then
		trim.Material = Enum.Material.Neon
		trim.Color = info.Color
	end

	if rarity == "Mythic" then
		part:AddTag(RarityGlow.RainbowTag)
	end
end

return RarityGlow
