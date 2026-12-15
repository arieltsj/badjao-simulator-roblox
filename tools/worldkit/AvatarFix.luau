-- Fixes AI-generated NPC avatars (ServerStorage.NPCAvatars) that rest in an A-pose. Roblox's default
-- R15 animations assume arms hanging down at rest, so A-pose rigs walk with their arms spread out
-- ("flying"). This rotates each arm down about the shoulder and rewrites only the arm-side shoulder
-- attachment, so the joint frames on the torso (the axes animations rotate about) stay unchanged.
-- Build-time only: run once per new avatar, in Edit mode.
--   require(game.ServerStorage.WorldKit.AvatarFix).fixAll()

local AvatarFix = {}

local function armParts(model, side)
	return {
		model:FindFirstChild(side .. "UpperArm"),
		model:FindFirstChild(side .. "LowerArm"),
		model:FindFirstChild(side .. "Hand"),
	}
end

-- Rotation that turns unit vector a onto unit vector b.
local function rotationBetween(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	local angle = math.acos(math.clamp(a:Dot(b), -1, 1))
	if axis.Magnitude < 1e-6 then
		return CFrame.new()
	end
	return CFrame.fromAxisAngle(axis.Unit, angle)
end

-- Returns the arm's angle from straight down before the fix (degrees), or nil if the rig doesn't match.
function AvatarFix.fixArm(model: Model, side: string, outwardDegrees: number?): number?
	local torso = model:FindFirstChild("UpperTorso")
	local upper = model:FindFirstChild(side .. "UpperArm")
	if not (torso and upper) then
		return nil
	end
	local a0 = torso:FindFirstChild(side .. "ShoulderRigAttachment")
	local a1 = upper:FindFirstChild(side .. "ShoulderRigAttachment")
	local elbow = upper:FindFirstChild(side .. "ElbowRigAttachment")
	if not (a0 and a1 and elbow) then
		return nil
	end
	local down = -torso.CFrame.UpVector
	local outward = torso.CFrame.RightVector * (if side == "Right" then 1 else -1)
	-- target: straight down, tilted slightly outward so the arms clear the hips
	local tilt = math.rad(outwardDegrees or 4)
	local target = (down * math.cos(tilt) + outward * math.sin(tilt)).Unit
	local pivot = a1.WorldPosition
	local dir = (elbow.WorldPosition - pivot).Unit
	local before = math.deg(math.acos(math.clamp(dir:Dot(down), -1, 1)))
	if before < 10 then
		return before -- already hanging down
	end
	local r = rotationBetween(dir, target)
	local function rotate(cf: CFrame): CFrame
		return CFrame.new(pivot) * r * CFrame.new(-pivot) * cf
	end
	for _, p in armParts(model, side) do
		if p then
			p.CFrame = rotate(p.CFrame)
		end
	end
	-- keep the joint at rest: the arm-side attachment must coincide with the torso-side one
	a1.CFrame = upper.CFrame:Inverse() * a0.WorldCFrame
	return before
end

function AvatarFix.fix(model: Model): string
	if model:GetAttribute("ArmsFixed") then
		return model.Name .. ": already fixed"
	end
	local l = AvatarFix.fixArm(model, "Left")
	local r = AvatarFix.fixArm(model, "Right")
	model:SetAttribute("ArmsFixed", true)
	return ("%s: left arm %s°, right arm %s° → down"):format(model.Name, tostring(l and math.floor(l)), tostring(r and math.floor(r)))
end

function AvatarFix.fixAll(): string
	local out = {}
	for _, m in game:GetService("ServerStorage").NPCAvatars:GetChildren() do
		if m:IsA("Model") then
			table.insert(out, AvatarFix.fix(m))
		end
	end
	return table.concat(out, "\n")
end

return AvatarFix
