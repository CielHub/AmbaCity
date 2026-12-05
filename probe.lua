-- GROWCITY PROBE v23: bedah daftar drop GrowCity.
-- Jalanin di world yang ADA drop tergeletak di tanah (habis break block).
-- Fase 1: dump instans DropRenderer (.drops + .byUid) dan fungsi TakeDrop.
-- Fase 2: lu punya 6 detik buat BERDIRI di atas satu drop — probe cek
-- drop-nya hilang sendiri nggak (game auto-take) atau tetap (perlu TakeDrop).
-- Panel + print + setclipboard.
local out = {}
local function add(s) out[#out + 1] = tostring(s) end
add("== GROWCITY PROBE v23 ==")

local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local pg = LP and LP:FindFirstChild("PlayerGui")
local label
if pg then
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCProbe"
    gui.ResetOnSpawn = false
    label = Instance.new("TextLabel")
    label.Size = UDim2.new(0, 580, 0, 340)
    label.Position = UDim2.new(0, 8, 0, 40)
    label.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    label.BackgroundTransparency = 0.3
    label.TextColor3 = Color3.fromRGB(140, 255, 160)
    label.Font = Enum.Font.Code
    label.TextSize = 13
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextYAlignment = Enum.TextYAlignment.Top
    label.Parent = gui
    gui.Parent = pg
end
local function show()
    local txt = table.concat(out, "\n")
    if label then label.Text = txt end
    print(txt)
    if setclipboard then pcall(setclipboard, txt) end
end

local all = {}
if getgc then
    local ok, res = pcall(getgc, true)
    if ok and type(res) == "table" then all = res end
end

local drInst, takeDropFn
for _, v in ipairs(all) do
    if type(v) == "table" then
        if not drInst and type(rawget(v, "drops")) == "table" and type(rawget(v, "byUid")) == "table"
            and rawget(v, "localUserId") ~= nil then
            drInst = v
        end
    elseif type(v) == "function" and not takeDropFn then
        local skip = false
        if isexecutorclosure then
            local okE, isE = pcall(isexecutorclosure, v)
            if okE and isE then skip = true end
        end
        if not skip and getconstants then
            local okC, cs = pcall(getconstants, v)
            if okC and type(cs) == "table" then
                for _, c in pairs(cs) do
                    if c == "TakeDrop" then takeDropFn = v break end
                end
            end
        end
    end
end
add("DropRenderer=" .. tostring(drInst ~= nil) .. " TakeDropFn=" .. tostring(takeDropFn ~= nil))

local function dumpDrops(tag)
    if not drInst then add(tag .. ": tidak ada instans") return 0 end
    local drops = rawget(drInst, "drops")
    local byUid = rawget(drInst, "byUid")
    local n, nb = 0, 0
    for _ in pairs(drops) do n += 1 end
    for _ in pairs(byUid) do nb += 1 end
    add(tag .. ": drops=" .. n .. " byUid=" .. nb .. " px=" .. tostring(rawget(drInst, "px")) .. " ts=" .. tostring(rawget(drInst, "ts")))
    local shown = 0
    for k, e in pairs(drops) do
        if shown >= 5 then break end
        shown += 1
        if type(e) == "table" then
            local fs = {}
            for fk, fv in pairs(e) do
                local tv = type(fv)
                if tv == "number" or tv == "string" or tv == "boolean" then
                    fs[#fs + 1] = tostring(fk) .. "=" .. tostring(fv)
                else
                    fs[#fs + 1] = tostring(fk) .. "<" .. tv .. ">"
                end
            end
            table.sort(fs)
            add("  [" .. tostring(k) .. "] " .. table.concat(fs, " "))
        else
            add("  [" .. tostring(k) .. "] <" .. type(e) .. "> " .. tostring(e))
        end
    end
    return n
end

local n0 = dumpDrops("fase 1")

if takeDropFn then
    local okN, nm = pcall(debug.info, takeDropFn, "n")
    add("TakeDropFn nama=" .. tostring(okN and nm))
    if getupvalues then
        local okU, ups = pcall(getupvalues, takeDropFn)
        if okU and type(ups) == "table" then
            local us = {}
            for i, u in pairs(ups) do us[#us + 1] = i .. "<" .. type(u) .. ">" end
            add("  upvalues: " .. table.concat(us, " "))
        end
    end
end

if drInst and n0 > 0 then
    add("-- SEKARANG BERDIRI DI ATAS SATU DROP (6 detik) --")
    show()
    task.wait(6)
    local n1 = dumpDrops("fase 2 (habis berdiri di atas drop)")
    if n1 < n0 then
        add("KESIMPULAN: drop BERKURANG sendiri -> game AUTO-TAKE pas kena badan. Script cukup tau posisi drop.")
    elseif n1 == n0 then
        add("KESIMPULAN: drop TIDAK berkurang -> perlu panggil TakeDrop manual.")
    end
else
    add("fase 2 dilewati (tidak ada drop di tanah — break dulu beberapa block sampai seed/item jatuh, jalanin ulang)")
end

add("== PROBE v23 SELESAI ==")
show()
