-- PetModel: builds a pet from the rows of PetData. The model stands on its part Root (y = 0 is the ground) and looks
-- to -Z; all other parts are welded to Root, so moving Root moves the whole pet. Legs, wings, the tail and the head are
-- welded to small invisible parts Joint, which PetMoves turns.
local Config = require(script.Parent:WaitForChild("Config"))
local PetData = require(script.Parent:WaitForChild("PetData"))

local PetModel = {}

local MATERIAL = { P = Enum.Material.SmoothPlastic, N = Enum.Material.Neon, G = Enum.Material.Glass }

-- the camera of ItemIcon looks at a weapon from the side; this grip turns a pet with its face to that camera
local VIEW = CFrame.Angles(0, math.rad(116), 0) * CFrame.Angles(math.rad(-12), 0, 0) * CFrame.Angles(0, 0, math.rad(29))
local FACE = CFrame.Angles(0, math.rad(152), 0) * CFrame.Angles(math.rad(-10), 0, 0)
PetModel.GRIP = FACE * VIEW:Inverse()

local function rootPart(name)
	local root = Instance.new("Part")
	root.Name = name
	root.Size = Vector3.new(1, 0.2, 1)
	root.Transparency = 1
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	return root
end

local function fill(parent, root, index, moving, k)      -- k: so many times bigger
	local height = 0
	local joints = {}
	for i, j in ipairs(moving and PetData[index].parts.joints or {}) do
		local joint = rootPart("Joint")
		joint.Size = Vector3.new(0.2, 0.2, 0.2)
		joint.Massless = true
		joint:SetAttribute("Kind", j[1])
		joint:SetAttribute("Side", j[5])
		local offset = CFrame.new(j[2] * k, j[3] * k, j[4] * k)
		joint.CFrame = root.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0 = root
		weld.Part1 = joint
		weld.C0 = offset
		weld.Parent = joint
		joint.Parent = parent
		joints[i] = { part = joint, back = offset:Inverse() }
	end
	for _, r in ipairs(PetData[index].parts) do
		local part = Instance.new(r[1] == "W" and "WedgePart" or "Part")
		if r[1] == "C" then
			part.Shape = Enum.PartType.Cylinder
		elseif r[1] == "S" then
			part.Shape = Enum.PartType.Ball
		end
		part.Size = Vector3.new(r[2] * k, r[3] * k, r[4] * k)
		part.Color = Color3.fromRGB(r[11], r[12], r[13])
		part.Material = MATERIAL[r[14]]
		part.Transparency = r[14] == "G" and 0.25 or 0
		part.CastShadow = math.max(r[2], r[3], r[4]) > 1.4
		part.CanCollide = false
		part.CanTouch = false
		part.Massless = true
		local offset = CFrame.new(r[5] * k, r[6] * k, r[7] * k) * CFrame.Angles(math.rad(r[8]), math.rad(r[9]), math.rad(r[10]))
		part.CFrame = root.CFrame * offset
		local joint = joints[r[15]]
		local weld = Instance.new("Weld")
		weld.Part0 = joint and joint.part or root
		weld.Part1 = part
		weld.C0 = joint and joint.back * offset or offset
		weld.Parent = part
		part.Parent = parent
		height = math.max(height, (r[6] + r[3] / 2) * k)
	end
	return height
end

local templates = {}

-- tall: height of a giant in studs, nil = the usual size
function PetModel.build(index, tall)
	if tall then
		local model = Instance.new("Model")
		model.Name = PetData[index].name
		local root = rootPart("Root")
		root.Anchored = true
		root.Parent = model
		model.PrimaryPart = root
		local top = 0
		for _, r in ipairs(PetData[index].parts) do
			top = math.max(top, r[6] + r[3] / 2)
		end
		model:SetAttribute("Size", tall / top)
		model:SetAttribute("Height", fill(model, root, index, true, tall / top))
		return model
	end
	local template = templates[index]
	if not template then
		template = Instance.new("Model")
		template.Name = PetData[index].name
		local root = rootPart("Root")
		root.Anchored = true
		root.Parent = template
		template.PrimaryPart = root
		template:SetAttribute("Height", fill(template, root, index, true, 1))
		templates[index] = template
	end
	return template:Clone()
end

-- a Tool with the model of a pet, only for pictures in the interface
function PetModel.tool(pet)
	local tool = Instance.new("Tool")
	tool.Name = pet.name
	local handle = rootPart("Handle")
	handle.Parent = tool
	fill(tool, handle, pet.index, false, 1)
	tool.Grip = PetModel.GRIP
	local color = Instance.new("Color3Value")
	color.Name = "GuiColor"
	color.Value = Config.Rarity[pet.rarity].color
	color.Parent = tool
	return tool
end

return PetModel
