--!strict
-- Barangay tanods: one role NPC (Role "Tanod", the black-and-yellow uniform) stands on each part tagged
-- TanodSpot (Barangay Hall door and blotter counter, the tanod outpost), facing the marker's LookVector.
-- They are set dressing for now; they are never borrowed by jobs (role NPCs).

local CollectionService = game:GetService("CollectionService")

local NPCs = require(script.Parent.NPCs)

local Tanods = {}

function Tanods.Init()
	for _, spot in CollectionService:GetTagged("TanodSpot") do
		if spot:IsA("BasePart") then
			local ground = spot.Position - Vector3.new(0, spot.Size.Y / 2, 0)
			local ok, npc = pcall(NPCs.SpawnAt, ground, spot.CFrame.LookVector, "Tanods", "Tanod")
			if ok then
				npc.Model.Name = "Tanod"
			else
				warn("Tanods: couldn't place a tanod at", spot:GetFullName(), npc)
			end
		end
	end
end

return Tanods
