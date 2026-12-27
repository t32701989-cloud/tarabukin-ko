SCENARIO[NAME]()
for _, line in ipairs(M.log) do if not (NAME == "trip" and string.find(line, "teleport failed")) then failed += 1 print("LOG " .. NAME .. ": " .. line) end end
print(string.format("%s%s: %d checks, %d failed", NAME, DEFERRED and " (deferred)" or "", checks, failed))
