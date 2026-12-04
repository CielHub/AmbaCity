-- GrowCity Probe v7 -- bedah GameClient & kawan-kawan:
-- A) kunci modul GameClient
-- B) upvalue + konstanta fungsi tryUse / sendHarvest / pengirim TakeDrop
-- C) isi controlData milik instans InputSampler
-- D) instans DropRenderer (daftar drop hidup) & TreeRenderer (data pohon)
-- Jalanin SAAT di dalam world. Hasil: panel + otomatis disalin ke clipboard.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
local Shared = ReplicatedStorage:FindFirstChild("Shared")

local lines = {}
local function add(s) table.insert(lines, tostring(s)) end
add("== GROWCITY PROBE v7 ==")

local function keyDump(t, cap)
    if type(t) ~= "table" then return "(" .. type(t) .. ")" end
    local ks = {}
    for k in pairs(t) do table.insert(ks, k) end
    table.sort(ks, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}
    for i, k in ipairs(ks) do
        if i > (cap or 30) then table.insert(parts, "...") break end
        local v = rawget(t, k)
        local tv = type(v)
        if tv == "table" then
            local n = 0
            for _ in pairs(v) do n = n + 1 end
            table.insert(parts, tostring(k) .. "=tbl(" .. n .. ")")
        elseif tv == "number" or tv == "string" or tv == "boolean" then
            local s = tostring(v)
            if #s > 16 then s = s:sub(1, 16) .. "~" end
            table.insert(parts, tostring(k) .. "=" .. s)
        else
            table.insert(parts, tostring(k) .. "=" .. tv)
        end
    end
    return table.concat(parts, ", ")
end

local function fnName(fn)
    local ok, info = pcall(debug.info, fn, "n")
    return (ok and info ~= "" and info) or "?"
end

local function dumpFn(label, fn)
    add(label .. ":")
    if getupvalues then
        local okU, ups = pcall(getupvalues, fn)
        if okU and type(ups) == "table" then
            local parts = {}
            for name, u in pairs(ups) do
                local tu = type(u)
                if tu == "table" then
                    local tag = ""
                    if type(rawget(u, "fg")) == "table" then tag = " <WORLD>" end
                    if rawget(u, "userId") == LocalPlayer.UserId then tag = " <AKTOR>" end
                    table.insert(parts, tostring(name) .. "=tbl{" .. keyDump(u, 12) .. "}" .. tag)
                elseif tu == "function" then
                    table.insert(parts, tostring(name) .. "=fn(" .. fnName(u) .. ")")
                elseif tu == "Instance" then
                    table.insert(parts, tostring(name) .. "=Inst(" .. u.Name .. ")")
                else
                    table.insert(parts, tostring(name) .. "=" .. tu)
                end
            end
            table.sort(parts)
            for _, p in ipairs(parts) do add("    up " .. p) end
        else
            add("    upvalue tidak bisa dibaca")
        end
    end
    if getconstants then
        local okC, cs = pcall(getconstants, fn)
        if okC and type(cs) == "table" then
            local strs = {}
            for _, c in ipairs(cs) do
                if type(c) == "string" and #c <= 40 then table.insert(strs, c) end
            end
            if #strs > 0 then add("    konstanta: " .. table.concat(strs, " | ")) end
        end
    end
end

-- modul by name dari loaded modules
local byName = {}
do
    local okGLM, mods = pcall(getloadedmodules)
    if okGLM and type(mods) == "table" then
        for _, m in ipairs(mods) do
            if not byName[m.Name] then byName[m.Name] = m end
        end
    end
end
local function modTab(name)
    local m = (Shared and Shared:FindFirstChild(name)) or byName[name]
    if not m then return nil end
    local ok, r = pcall(require, m)
    if ok and type(r) == "table" then return r end
    return nil
end

-- A) GameClient
local gc = modTab("GameClient")
if gc then
    add("GameClient: " .. keyDump(gc, 60))
else
    add("GameClient: tidak bisa di-require (mungkin bukan modul table)")
end

if not getgc then
    add("getgc: TIDAK ADA")
else
    local okG, all = pcall(getgc, true)
    if not okG or type(all) ~= "table" then all = {} end
    add("getgc: " .. #all .. " objek")

    -- B) fungsi target di GameClient
    local done = {}
    for _, v in ipairs(all) do
        if type(v) == "function" then
            local skip = false
            if isexecutorclosure then
                local okE, isE = pcall(isexecutorclosure, v)
                if okE and isE then skip = true end
            end
            if not skip then
                local nm = fnName(v)
                if (nm == "tryUse" or nm == "sendHarvest") and not done[nm] then
                    done[nm] = true
                    dumpFn("FN " .. nm, v)
                elseif not done.TakeDrop and getconstants then
                    local okC, cs = pcall(getconstants, v)
                    if okC and type(cs) == "table" then
                        for _, c in ipairs(cs) do
                            if c == "TakeDrop" then
                                done.TakeDrop = true
                                dumpFn("FN pengirim-TakeDrop", v)
                                break
                            end
                        end
                    end
                end
            end
        end
        if done.tryUse and done.sendHarvest and done.TakeDrop then break end
    end

    -- C) InputSampler instance -> controlData
    local isCls = modTab("InputSampler")
    if isCls then
        for _, v in ipairs(all) do
            if type(v) == "table" and getmetatable(v) == isCls then
                add("InputSampler.controlData: " .. keyDump(v.controlData, 20))
                break
            end
        end
    end

    -- D) instans DropRenderer & TreeRenderer
    for _, nm in ipairs({ "DropRenderer", "TreeRenderer" }) do
        local cls = modTab(nm)
        if cls then
            local found = 0
            for _, v in ipairs(all) do
                if type(v) == "table" and getmetatable(v) == cls then
                    found = found + 1
                    if found == 1 then
                        add(nm .. " instans: " .. keyDump(v, 30))
                        -- cari field table terbesar (kandidat daftar item/pohon)
                        local bestK, bestN = nil, 0
                        for k, val in pairs(v) do
                            if type(val) == "table" then
                                local n = 0
                                for _ in pairs(val) do n = n + 1 end
                                if n > bestN then bestK, bestN = k, n end
                            end
                        end
                        if bestK then
                            local lst = v[bestK]
                            add("  field terbesar " .. tostring(bestK) .. " (" .. bestN .. "):")
                            local shown = 0
                            for kk, vv in pairs(lst) do
                                shown = shown + 1
                                if shown > 3 then break end
                                if type(vv) == "table" then
                                    add("    [" .. tostring(kk) .. "] tbl{" .. keyDump(vv, 14) .. "}")
                                else
                                    add("    [" .. tostring(kk) .. "] " .. type(vv) .. " " .. tostring(vv))
                                end
                            end
                        end
                    end
                end
            end
            add("instans " .. nm .. ": " .. found)
        else
            add(nm .. ": class tidak bisa di-require")
        end
    end
end

-- ---------- keluaran ----------
for _, s in ipairs(lines) do print(s) end
pcall(function()
    local f = setclipboard or toclipboard
    if type(f) == "function" then f(table.concat(lines, "\n")) end
end)
if PlayerGui then
    pcall(function()
        local old = PlayerGui:FindFirstChild("GrowCityProbe")
        if old then old:Destroy() end
        local gui = Instance.new("ScreenGui")
        gui.Name = "GrowCityProbe"
        gui.ResetOnSpawn = false
        local frame = Instance.new("ScrollingFrame")
        frame.Size = UDim2.new(0, 580, 0, 420)
        frame.Position = UDim2.new(0, 10, 0, 40)
        frame.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
        frame.BackgroundTransparency = 0.12
        frame.BorderSizePixel = 0
        frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
        frame.CanvasSize = UDim2.new(0, 0, 0, 0)
        frame.ScrollBarThickness = 6
        frame.Parent = gui
        local layout = Instance.new("UIListLayout")
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Parent = frame
        for i, s in ipairs(lines) do
            local lb = Instance.new("TextLabel")
            lb.Size = UDim2.new(1, -8, 0, 15)
            lb.BackgroundTransparency = 1
            lb.TextColor3 = Color3.fromRGB(220, 255, 220)
            lb.Font = Enum.Font.Code
            lb.TextSize = 13
            lb.TextXAlignment = Enum.TextXAlignment.Left
            lb.Text = s
            lb.LayoutOrder = i
            lb.Parent = frame
        end
        gui.Parent = PlayerGui
    end)
end
