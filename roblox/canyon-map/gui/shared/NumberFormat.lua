-- NumberFormat: 9 999 -> "9 999", 12 345 -> "12.3K", 4 500 000 -> "4.5M".
local NumberFormat = {}

local SUFFIX = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No" }

-- Full number with thin groups of three digits.
function NumberFormat.full(n)
	if n ~= n or math.abs(n) == math.huge then
		return "0"
	end
	if math.abs(n) >= 1e15 then
		return NumberFormat.short(n)
	end
	local digits = string.format("%.0f", math.floor(math.abs(n)))
	local spaced = string.gsub(string.reverse(digits), "(%d%d%d)", "%1 ")
	local grouped = string.gsub(string.reverse(spaced), "^%s+", "")
	return (n <= -1 and "-" or "") .. grouped
end

-- Short number; always rounded down, so the player never sees more than there is.
function NumberFormat.short(n)
	if n ~= n or math.abs(n) == math.huge then
		return "0"
	end
	local a = math.floor(math.abs(n))
	if a < 10000 then
		return NumberFormat.full(n)
	end
	local index = 0
	while a >= 1000 and index < #SUFFIX do
		a = a / 1000
		index = index + 1
	end
	local text
	if a >= 1000 then
		text = string.format("%.2e", a)
	elseif a >= 100 then
		text = string.format("%d", math.floor(a))
	else
		text = string.gsub(string.format("%.1f", math.floor(a * 10 + 1e-6) / 10), "%.0$", "")
	end
	return (n < 0 and "-" or "") .. text .. SUFFIX[index]
end

return NumberFormat
