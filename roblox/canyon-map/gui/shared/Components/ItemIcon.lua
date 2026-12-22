-- ItemIcon: picture of a Tool. The Tool's own TextureId wins, then a drawn picture with the name of the Tool (ItemPictures);
-- otherwise the real model of the Tool is shown in a ViewportFrame, always from the same side and with the same light.
-- A Tool without a model gets a simple drawn icon.
local Root = script.Parent.Parent
local Kit = require(Root.Kit)
local Icons = require(Root.Icons)

local FOV = 10                                      -- a narrow lens: almost no perspective
local VIEW = CFrame.Angles(0, math.rad(116), 0) * CFrame.Angles(math.rad(-12), 0, 0) * CFrame.Angles(0, 0, math.rad(29))
local INK = Color3.fromRGB(20, 17, 27)
local INK_WIDTH = 0.026                             -- outline, part of the picture height

local function corners(part, fn)
	local half = part.Size / 2
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = -1, 1, 2 do
				fn(part.CFrame * Vector3.new(half.X * x, half.Y * y, half.Z * z))
			end
		end
	end
end

local function bare(part)
	local copy = part:Clone()
	for _, child in ipairs(copy:GetChildren()) do
		if not child:IsA("DataModelMesh") then      -- welds, scripts and effects are not needed in a picture
			child:Destroy()
		end
	end
	return copy
end

local function modelIcon(tool, size, parent)
	local parts = {}
	for _, part in ipairs(tool:GetDescendants()) do
		if part:IsA("BasePart") and part.Transparency < 1 then
			table.insert(parts, part)
		end
	end
	if #parts == 0 then
		return nil
	end
	local viewport = Kit.make("ViewportFrame", {
		Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size),
		Ambient = Color3.fromRGB(172, 170, 184), LightColor = Color3.fromRGB(150, 142, 126),
	}, nil)

	-- everything is moved into the space of the hand: up is +Y, forward is -Z
	local handle = tool:FindFirstChild("Handle")
	local hand = handle and handle.CFrame * tool.Grip or parts[1].CFrame
	local copies = {}
	local low, high = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for i, part in ipairs(parts) do
		local copy = bare(part)
		copy.CFrame = hand:ToObjectSpace(part.CFrame)
		corners(copy, function(point)
			local p = VIEW:PointToObjectSpace(point)
			low = Vector3.new(math.min(low.X, p.X), math.min(low.Y, p.Y), math.min(low.Z, p.Z))
			high = Vector3.new(math.max(high.X, p.X), math.max(high.Y, p.Y), math.max(high.Z, p.Z))
		end)
		copies[i] = copy
	end
	local extent = math.max(high.X - low.X, high.Y - low.Y)
	local distance = extent * 1.07 / 2 / math.tan(math.rad(FOV / 2)) + (high.Z - low.Z) / 2
	local eye = VIEW * CFrame.new((low.X + high.X) / 2, (low.Y + high.Y) / 2, (low.Z + high.Z) / 2 + distance)
	viewport.CurrentCamera = Kit.make("Camera", { CFrame = eye, FieldOfView = FOV }, viewport)
	viewport.LightDirection = eye:VectorToWorldSpace(Vector3.new(0.55, -0.75, -0.55))

	-- outline: slightly bigger dark copies behind the weapon, enlarged so that the lens shows them in the same place
	local ink = extent * INK_WIDTH
	local far = 1 + (high.Z - low.Z + ink * 4) / distance
	for _, copy in ipairs(copies) do
		if math.max(copy.Size.X, copy.Size.Y, copy.Size.Z) > ink * 3 then
			local shade = copy:Clone()
			local place = copy.CFrame
			if copy:IsA("WedgePart") then                 -- the slope has to move outwards too
				local slope = Vector3.new(0, copy.Size.Z, -copy.Size.Y).Unit * ink * 0.6
				place = place * CFrame.new(slope)
			end
			local at = eye:PointToObjectSpace(place.Position) * far
			shade.Size = (copy.Size + Vector3.new(ink * 2, ink * 2, ink * 2)) * far
			shade.CFrame = place.Rotation + eye:PointToWorldSpace(at)
			shade.Color = INK
			shade.Parent = viewport
		end
	end
	for _, copy in ipairs(copies) do
		copy.Parent = viewport
	end
	viewport.Parent = parent
	return viewport
end

return function(tool, size, parent)
	if tool.TextureId ~= "" then
		return Kit.make("ImageLabel", {
			Name = "Icon", BackgroundTransparency = 1, Image = tool.TextureId, ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(size, size),
		}, parent)
	end
	local icon = not Icons.has(tool.Name) and modelIcon(tool, size, parent) or nil
	if icon then
		return icon
	end
	if Icons.has(tool.Name) then                          -- a little smaller than the box: the outline needs a place
		local box = Kit.make("Frame", { Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size) }, parent)
		icon = Icons.new(tool.Name, math.floor(size * 0.88), box, nil, math.max(2, size * 0.04))
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		return box
	end
	local name = tool:GetAttribute("GuiIcon")
	if type(name) ~= "string" or not Icons.has(name) then
		name = "box"
	end
	local drawn = math.floor(size * 0.72)
	local box = Kit.make("Frame", { Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size) }, parent)
	icon = Icons.new(name, drawn, box)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	return box
end
