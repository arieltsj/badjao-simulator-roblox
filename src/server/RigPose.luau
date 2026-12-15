--!strict
-- Works out where a character's parts end up for a keyframe of an animation, without playing it, so
-- props can be placed where the animation's hands will actually be on this avatar (body sizes differ).
-- Supports both R15 joint kinds: AnimationConstraint (the avatar joint upgrade) and Motor6D.

local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")

local RigPose = {}

type Joint = { Part0: string, C0: CFrame, C1: CFrame }

-- Joints of `character` keyed by the name of the part they move (Part1).
function RigPose.Joints(character: Model): { [string]: Joint }
	local joints: { [string]: Joint } = {}
	for _, d in character:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			local a0, a1 = d.Attachment0, d.Attachment1
			if a0 and a1 and a0.Parent and a1.Parent then
				joints[a1.Parent.Name] = { Part0 = a0.Parent.Name, C0 = a0.CFrame, C1 = a1.CFrame }
			end
		elseif d:IsA("Motor6D") then
			if d.Part0 and d.Part1 then
				joints[d.Part1.Name] = { Part0 = d.Part0.Name, C0 = d.C0, C1 = d.C1 }
			end
		end
	end
	return joints
end

-- CFrame of every posed part relative to the HumanoidRootPart, for one Keyframe.
function RigPose.Solve(joints: { [string]: Joint }, keyframe: Keyframe): { [string]: CFrame }
	local transforms: { [string]: CFrame } = {}
	for _, pose in keyframe:GetDescendants() do
		if pose:IsA("Pose") then
			transforms[pose.Name] = pose.CFrame
		end
	end
	local result: { [string]: CFrame } = { HumanoidRootPart = CFrame.identity }
	local function solve(name: string): CFrame?
		local known = result[name]
		if known then
			return known
		end
		local joint = joints[name]
		if not joint then
			return nil
		end
		local parent = solve(joint.Part0)
		if not parent then
			return nil
		end
		local cf = parent * joint.C0 * (transforms[name] or CFrame.identity) * joint.C1:Inverse()
		result[name] = cf
		return cf
	end
	for name in joints do
		solve(name)
	end
	return result
end

local cache: { [string]: KeyframeSequence } = {}

-- The KeyframeSequence behind an animation asset (cached; yields the first time). nil if it fails.
function RigPose.Sequence(animationId: string): KeyframeSequence?
	if cache[animationId] then
		return cache[animationId]
	end
	local ok, sequence = pcall(function()
		return KeyframeSequenceProvider:GetKeyframeSequenceAsync(animationId)
	end)
	if ok and sequence then
		cache[animationId] = sequence
		return sequence
	end
	warn("RigPose: couldn't load keyframes of " .. animationId .. ": " .. tostring(sequence))
	return nil
end

return RigPose
