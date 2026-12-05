-- GROWCITY PROBE v17: bedah data pohon (TreeRenderer) + pemain (playersInWorld).
-- Jalanin di world yang ADA pohonnya. Panel + print + setclipboard.
-- v17: tes instans dilonggarkan + jalur cadangan upvalue tryUse (jalur yang
-- terbukti di probe v7) kalau scan getgc langsung meleset.
local out = {}
local function add(s) out[#out + 1] = tostring(s) end
add("== GROWCITY PROBE v17 ==")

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

local function dumpEntry(e, prefix)
    if type(e) ~= "table" then
        add(prefix .. "= " .. type(e) .. " " .. tostring(e))
        return
    end
    local ks = {}
    for k, v in pairs(e) do
        local val
        if type(v) == "table" then
            local sub = {}
            for k2 in pairs(v) do sub[#sub + 1] = tostring(k2) if #sub >= 8 then break end end
            val = "tbl{" .. table.concat(sub, ",") .. "}"
        elseif type(v) == "function" then
            val = "fn"
        else
            val = tostring(v)
        end
        ks[#ks + 1] = tostring(k) .. "=" .. val
        if #ks >= 22 then break end
    end
    add(prefix .. ": " .. table.concat(ks, ", "))
end

add("serverTime=" .. tostring(workspace:GetServerTimeNow()) .. " os.time=" .. tostring(os.time()))

-- kumpulkan objek
local all = {}
if getgc then
    local ok, res = pcall(getgc, true)
    if ok and type(res) == "table" then all = res end
end
add("getgc: " .. #all .. " objek")

-- 1) instans TreeRenderer: tabel ber-field trees + salah satu throws/visuals/container
local function isTrInst(v)
    return type(v) == "table" and type(rawget(v, "trees")) == "table"
        and (rawget(v, "throws") ~= nil or rawget(v, "visuals") ~= nil or rawget(v, "container") ~= nil)
end
local function isWorldT(v)
    return type(v) == "table" and type(rawget(v, "fg")) == "table" and type(rawget(v, "bg")) == "table"
        and type(rawget(v, "w")) == "number" and type(rawget(v, "h")) == "number"
end
local trInst, world
for _, v in ipairs(all) do
    if type(v) == "table" then
        if not trInst and isTrInst(v) then trInst = v end
        if not world and isWorldT(v) then world = v end
    end
end
-- jalur cadangan: upvalue tryUse (terbukti di probe v7)
if (not trInst or not world) and getupvalues then
    local tryUseFn
    for _, v in ipairs(all) do
        if type(v) == "function" then
            local skip = false
            if isexecutorclosure then
                local okE, isE = pcall(isexecutorclosure, v)
                if okE and isE then skip = true end
            end
            if not skip then
                local okN, nm = pcall(debug.info, v, "n")
                if okN and nm == "tryUse" then tryUseFn = v break end
            end
        end
    end
    if tryUseFn then
        local okU, ups = pcall(getupvalues, tryUseFn)
        if okU and type(ups) == "table" then
            for _, u in pairs(ups) do
                if type(u) == "table" then
                    if not trInst and isTrInst(u) then trInst = u end
                    if not world and isWorldT(u) then world = u end
                end
            end
        end
        add("jalur tryUse: dipakai, instans=" .. tostring(trInst ~= nil) .. " world=" .. tostring(world ~= nil))
    else
        add("jalur tryUse: tryUse tidak ketemu")
    end
end

local firstKey, firstEntry
if trInst then
    local trees = rawget(trInst, "trees")
    local n, nk = 0, {}
    for k, e in pairs(trees) do
        n += 1
        if #nk < 4 then nk[#nk + 1] = k end
        if not firstKey then firstKey, firstEntry = k, e end
    end
    add("TreeRenderer instans: KETEMU, trees isi=" .. n .. " pohon")
    add("  contoh key: " .. table.concat(nk, " | ") .. " (type " .. type(firstKey) .. ")")
    local shown = 0
    for k, e in pairs(trees) do
        dumpEntry(e, "  tree[" .. tostring(k) .. "]")
        shown += 1
        if shown >= 4 then break end
    end
else
    add("TreeRenderer instans: TIDAK ketemu")
end

-- 2) class TreeRenderer: coba get/info/isRipe di pohon pertama
local Shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
local TRClass
if Shared then
    local ok, m = pcall(require, Shared:FindFirstChild("TreeRenderer"))
    if ok then TRClass = m end
end
if TRClass and firstKey ~= nil then
    local x, y
    if type(firstKey) == "number" and world then
        x = firstKey % world.w
        y = math.floor(firstKey / world.w)
    elseif type(firstKey) == "string" then
        local a, b = tostring(firstKey):match("^(%d+)[,;:](%d+)$")
        if a then x, y = tonumber(a), tonumber(b) end
    end
    if type(firstEntry) == "table" then
        local ex, ey = rawget(firstEntry, "x"), rawget(firstEntry, "y")
        if type(ex) == "number" and type(ey) == "number" then x, y = ex, ey end
    end
    add("  uji class di tile x=" .. tostring(x) .. " y=" .. tostring(y))
    if x and y then
        for _, fname in ipairs({ "info", "get", "isRipe" }) do
            local f = rawget(TRClass, fname)
            if type(f) == "function" then
                local ok1, r1 = pcall(f, x, y)
                if ok1 and r1 ~= nil then
                    if type(r1) == "table" then dumpEntry(r1, "  class." .. fname .. "(x,y)") else add("  class." .. fname .. "(x,y) = " .. tostring(r1)) end
                else
                    local ok2, r2 = pcall(f, TRClass, x, y)
                    if ok2 and r2 ~= nil then
                        if type(r2) == "table" then dumpEntry(r2, "  class." .. fname .. "(:x,y)") else add("  class." .. fname .. "(:x,y) = " .. tostring(r2)) end
                    else
                        add("  class." .. fname .. ": dua cara panggil gagal/nil (" .. tostring(r1):sub(1, 60) .. ")")
                    end
                end
            end
        end
    end
else
    add("class TreeRenderer: " .. (TRClass and "ada, tapi belum ada pohon buat uji" or "gagal require"))
end

-- 3) playersInWorld dari world
if world then
    local piw = rawget(world, "playersInWorld")
    add("world: " .. tostring(rawget(world, "name")) .. " playersInWorld type=" .. type(piw))
    if type(piw) == "table" then
        local n, shown = 0, 0
        for k, e in pairs(piw) do
            n += 1
            if shown < 3 then
                if type(e) == "table" then dumpEntry(e, "  piw[" .. tostring(k) .. "]") else add("  piw[" .. tostring(k) .. "] = " .. tostring(e)) end
                shown += 1
            end
        end
        add("  playersInWorld isi=" .. n)
    else
        add("  playersInWorld = " .. tostring(piw))
    end
else
    add("world: TIDAK ketemu")
end

-- 4) aktor pemain lain (userId beda) — sumber posisi pemain
local others = {}
for _, v in ipairs(all) do
    if type(v) == "table" then
        local uid = rawget(v, "userId")
        if type(uid) == "number" and uid ~= LP.UserId and type(rawget(v, "api")) == "table"
            and type(rawget(v, "x")) == "number" and type(rawget(v, "y")) == "number" then
            others[uid] = v
        end
    end
end
local nOth = 0
for uid, a in pairs(others) do
    nOth += 1
    if nOth <= 3 then dumpEntry(a, "  aktor lain uid=" .. uid) end
end
add("aktor pemain lain: " .. nOth .. " userId unik")

add("== PROBE v17 SELESAI ==")
show()
