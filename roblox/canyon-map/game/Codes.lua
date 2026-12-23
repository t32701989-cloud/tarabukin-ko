-- Codes: promo codes, only the server knows them. A code is written here in capital letters without spaces; a player may write it in small
-- ones. Every player can use a code once. To add one, copy a line and publish the game again.
-- prizes: the same as in Config.Season.levels. till: the last moment in UTC, nil = works always:
--   till = { year = 2027, month = 1, day = 15, hour = 0, min = 0 }
local Codes = {
	["КАНЬОН"] = { prizes = { { kind = "money", money = 1000 }, { kind = "coins", coins = 20 } } },
	["НОВЫЙГОД"] = { prizes = { { kind = "spins", spins = 1 }, { kind = "coins", coins = 30 } } },
	["БОСС"] = { prizes = { { kind = "boost", stat = "Strength", minutes = 30 } } },
}

-- small letters become capital ones, Ё becomes Е, spaces are left out. nil: this is not a text
local function clean(text)
	if type(text) ~= "string" or #text > 120 or not utf8.len(text) then
		return nil
	end
	local out = {}
	for _, c in utf8.codes(text) do
		if c >= 1072 and c <= 1103 or c >= 97 and c <= 122 then
			c = c - 32
		elseif c == 1105 or c == 1025 then
			c = 1045
		end
		if c > 32 and c ~= 160 then
			table.insert(out, utf8.char(c))
		end
	end
	return table.concat(out)
end

local list = {}
for name, code in pairs(Codes) do
	list[clean(name)] = code
end

-- returns the clean code and its row, or nil and the reason: a name in Config.Text
return function(text)
	local name = clean(text)
	local code = name and list[name]
	if not code then
		return nil, "codeWrong"
	elseif code.till and os.time(code.till) <= os.time() then
		return nil, "codeOld"
	end
	return name, code
end
