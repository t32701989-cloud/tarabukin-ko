-- ItemIcon: picture of a Tool: its own TextureId, or a built-in icon.
local Root = script.Parent.Parent
local Kit = require(Root.Kit)
local Icons = require(Root.Icons)

return function(tool, size, parent)
	if tool.TextureId ~= "" then
		return Kit.make("ImageLabel", {
			Name = "Icon", BackgroundTransparency = 1, Image = tool.TextureId, ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(size, size),
		}, parent)
	end
	local name = tool:GetAttribute("GuiIcon")
	if type(name) ~= "string" or not Icons.has(name) then
		name = "box"
	end
	return Icons.new(name, size, parent)
end
