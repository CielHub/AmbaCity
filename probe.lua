-- GROWCITY PROBE v18: bedah SELEKSI item (buat perbaiki tanam yang seed-nya hilang).
-- Jalanin di world farm, tas harus berisi Cave Background Seed.
-- Panel + print + setclipboard.
local out = {}
local function add(s) out[#out + 1] = tostring(s) end
add("== GROWCITY PROBE v18 ==")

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
local function shallow(e, prefix)
    if type(e) ~= "table" then add(prefix .. "= " .. type(e) .. " " .. tostring(e)) return end
    local ks = {}
    for k, v in pairs(e) do
        ks[#ks + 1] = tostring(k) .. "=" .. (type(v) == "table" and "tbl" or type(v) == "function" and "fn" or tostring(v))
        if #ks >= 18 then break end
    end
    add(prefix .. ": " .. table.concat(ks, ", "))
end

-- 1) ItemDB: cari Cave
local Shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
local ItemDB
if Shared then
    local ok, m = pcall(require, Shared:FindFirstChild("ItemDB"))
    if ok then ItemDB = m end
end
local caveId, caveKind
if ItemDB then
    for id, it in pairs(ItemDB) do
        if type(it) == "table" and type(it.name) == "string" and it.name:lower():find("cave", 1, true) then
            shallow(it, "ItemDB[" .. tostring(id) .. "]")
            if it.name:lower():find("seed", 1, true) and not caveId then
                caveId, caveKind = id, it.kind
            end
        end
    end
end
add("Cave seed: id=" .. tostring(caveId) .. " kind=" .. tostring(caveKind))

-- 2) panen tryUse -> tryPlant/tryPlace/backpack
local all = {}
if getgc then
    local ok, res = pcall(getgc, true)
    if ok and type(res) == "table" then all = res end
end
local tryPlant, tryPlace, backpack
for _, v in ipairs(all) do
    if type(v) == "function" then
        local skip = false
        if isexecutorclosure then
            local okE, isE = pcall(isexecutorclosure, v)
            if okE and isE then skip = true end
        end
        if not skip then
            local okN, nm = pcall(debug.info, v, "n")
            if okN and nm == "tryUse" then
                local okU, ups = pcall(getupvalues, v)
                if okU and type(ups) == "table" then
                    for _, u in pairs(ups) do
                        if type(u) == "function" then
                            local okN2, nm2 = pcall(debug.info, u, "n")
                            if okN2 then
                                if nm2 == "tryPlant" then tryPlant = u
                                elseif nm2 == "tryPlace" then tryPlace = u end
                            end
                        elseif type(u) == "table" and type(rawget(u, "onItemSelected")) == "function" then
                            backpack = u
                        end
                    end
                end
                break
            end
        end
    end
end
add("tryPlant=" .. tostring(tryPlant ~= nil) .. " tryPlace=" .. tostring(tryPlace ~= nil) .. " backpack=" .. tostring(backpack ~= nil))

local selFn = backpack and rawget(backpack, "onItemSelected")
if selFn then
    local okA, np, isv = pcall(debug.info, selFn, "a")
    add("onItemSelected arity: numparams=" .. tostring(okA and np) .. " variadic=" .. tostring(okA and isv))
    shallow(backpack, "backpack")
    local cells = rawget(backpack, "cells")
    if type(cells) == "table" then
        local idx = 0
        for k, c in pairs(cells) do
            idx += 1
            if idx <= 10 then
                if type(c) == "table" then shallow(c, "  cell[" .. tostring(k) .. "]") else add("  cell[" .. tostring(k) .. "] = " .. tostring(c)) end
            end
        end
        add("  cells total=" .. idx)
    end
end

-- 3) eksperimen seleksi: upvalue angka tryPlant/tryPlace sebelum & sesudah
local function snapNums(fn)
    local s = {}
    if not fn then return s end
    local okU, ups = pcall(getupvalues, fn)
    if okU and type(ups) == "table" then
        for i, u in pairs(ups) do
            if type(u) == "number" then s[i] = u end
        end
    end
    return s
end
local function diffReport(tag, fn, before)
    local after = snapNums(fn)
    local any = false
    for i, v in pairs(after) do
        if before[i] ~= v then
            add("  " .. tag .. " upvalue[" .. tostring(i) .. "]: " .. tostring(before[i]) .. " -> " .. tostring(v))
            any = true
        end
    end
    if not any then add("  " .. tag .. ": tidak ada upvalue angka berubah") end
end
if selFn and caveId and (tryPlant or tryPlace) then
    local target = tryPlant or tryPlace
    local function trial(tag, callFn)
        local before = snapNums(target)
        local ok, err = pcall(callFn)
        add("coba " .. tag .. ": ok=" .. tostring(ok) .. (ok and "" or (" err=" .. tostring(err):sub(1, 70))))
        diffReport("tryPlant", target, before)
        task.wait(0.3)
    end
    trial("(backpack, id)", function() return selFn(backpack, caveId) end)
    trial("(id)", function() return selFn(caveId) end)
    -- cari indeks cell berisi seed ini
    local cells = backpack and rawget(backpack, "cells")
    local cellIdx
    if type(cells) == "table" then
        for k, c in pairs(cells) do
            if type(c) == "table" and (rawget(c, "id") == caveId or rawget(c, "itemId") == caveId or rawget(c, "selectedId") == caveId) then
                cellIdx = k
                break
            elseif c == caveId then
                cellIdx = k
                break
            end
        end
    end
    add("cell berisi seed: " .. tostring(cellIdx))
    if cellIdx ~= nil then
        trial("(backpack, cellIdx)", function() return selFn(backpack, cellIdx) end)
        trial("(cellIdx)", function() return selFn(cellIdx) end)
    end
else
    add("eksperimen seleksi dilewati (selFn/caveId/fungsi tanam tidak lengkap)")
end

add("== PROBE v18 SELESAI ==")
show()
