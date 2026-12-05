-- GROWCITY PROBE v20: selectedId tinggal di mana? Diff isi tabel-tabel yang
-- bisa dijangkau tryPlant/tryPlace/backpack sesudah tiap cara panggil seleksi.
-- TIDAK menanam apa pun. Panel + print + setclipboard.
local out = {}
local function add(s) out[#out + 1] = tostring(s) end
add("== GROWCITY PROBE v20 ==")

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

local tryPlant, tryPlace, backpack
for _, v in ipairs(all) do
    if type(v) == "function" and not tryPlant then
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
            end
        end
    end
end
add("tryPlant=" .. tostring(tryPlant ~= nil) .. " tryPlace=" .. tostring(tryPlace ~= nil) .. " backpack=" .. tostring(backpack ~= nil))

-- kumpulkan semua tabel yang dipantau: backpack + upvalue tabel tryPlant/tryPlace
local watched = {} -- [tbl] = name
if backpack then watched[backpack] = "backpack" end
local function collect(fn, tag)
    if not fn then return end
    local okU, ups = pcall(getupvalues, fn)
    if okU and type(ups) == "table" then
        for i, u in pairs(ups) do
            if type(u) == "table" and not watched[u] then
                watched[u] = tag .. ".up" .. tostring(i)
            end
        end
    end
end
collect(tryPlant, "tryPlant")
collect(tryPlace, "tryPlace")
local nWatched = 0
for _ in pairs(watched) do nWatched += 1 end
add("tabel dipantau: " .. nWatched)

local function snap()
    local s = {}
    for t, name in pairs(watched) do
        for k, v in pairs(t) do
            local tv = type(v)
            if tv == "number" or tv == "string" or tv == "boolean" then
                s[name .. "." .. tostring(k)] = v
            end
        end
    end
    return s
end
local function diff(tag, before, after)
    local any = false
    for k, v in pairs(after) do
        if before[k] ~= v then
            add("  " .. tag .. ": " .. k .. " = " .. tostring(before[k]) .. " -> " .. tostring(v))
            any = true
        end
    end
    for k, v in pairs(before) do
        if after[k] == nil then
            add("  " .. tag .. ": " .. k .. " = " .. tostring(v) .. " -> nil")
            any = true
        end
    end
    if not any then add("  " .. tag .. ": tidak ada field berubah") end
end

local SEED = 15
local selFn = backpack and rawget(backpack, "onItemSelected")
local cells = backpack and rawget(backpack, "cells")
if selFn then
    local function trial(tag, fn)
        local b = snap()
        local ok, err = pcall(fn)
        task.wait(0.25)
        local a = snap()
        add("coba " .. tag .. ": ok=" .. tostring(ok) .. (ok and "" or (" err=" .. tostring(err):sub(1, 60))))
        diff(tag, b, a)
    end
    trial("sel(backpack, 15) [bentuk adapter lama]", function() return selFn(backpack, SEED) end)
    trial("sel(15) [id item]", function() return selFn(SEED) end)
    trial("sel(5) [indeks cell]", function() return selFn(5) end)
    if type(cells) == "table" and cells[5] then
        trial("sel(cell[5]) [tabel cell]", function() return selFn(cells[5]) end)
    end
else
    add("selFn tidak ketemu")
end

add("== PROBE v20 SELESAI ==")
show()
