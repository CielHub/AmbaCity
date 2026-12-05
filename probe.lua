-- GrowCity Probe v8 -- putaran rekognisi terakhir untuk lapisan aksi:
-- 1) konstanta + upvalue tryBreak / tryPlant / tryPlace (dari upvalue tryUse
--    atau scan nama fungsi)
-- 2) konstanta + upvalue InputSampler.Update (nulis worldMoveVector?)
-- 3) fungsi game yang memegang controlData sebagai upvalue (loop utama?)
-- Jalanin SAAT di dalam world. Hasil: panel + otomatis disalin ke clipboard.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
local Shared = ReplicatedStorage:FindFirstChild("Shared")

local lines = {}
local function add(s) table.insert(lines, tostring(s)) end
add("== GROWCITY PROBE v8 ==")

local function keyDump(t, cap)
    if type(t) ~= "table" then return "(" .. type(t) .. ")" end
    local ks = {}
    for k in pairs(t) do table.insert(ks, k) end
    table.sort(ks, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}
    for i, k in ipairs(ks) do
        if i > (cap or 24) then table.insert(parts, "...") break end
        local v = rawget(t, k)
        local tv = type(v)
        if tv == "table" then
            local n = 0
            for _ in pairs(v) do n = n + 1 end
            table.insert(parts, tostring(k) .. "=tbl(" .. n .. ")")
        elseif tv == "number" or tv == "string" or tv == "boolean" then
            local s = tostring(v)
            if #s > 14 then s = s:sub(1, 14) .. "~" end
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

local function dumpFn(label, fn, constCap)
    add("FN " .. label .. ":")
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
                    if rawget(u, "worldMoveVector") ~= nil then tag = " <CONTROL>" end
                    table.insert(parts, tostring(name) .. "=tbl{" .. keyDump(u, 10) .. "}" .. tag)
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
                if type(c) == "string" and #c <= 48 then table.insert(strs, c) end
            end
            if #strs > 0 then
                if #strs > (constCap or 45) then
                    local cut = {}
                    for i = 1, (constCap or 45) do cut[i] = strs[i] end
                    add("    konstanta(" .. #strs .. "): " .. table.concat(cut, " | ") .. " | ...")
                else
                    add("    konstanta: " .. table.concat(strs, " | "))
                end
            end
        end
    end
end

if not getgc then
    add("getgc: TIDAK ADA")
else
    local okG, all = pcall(getgc, true)
    if not okG or type(all) ~= "table" then all = {} end
    add("getgc: " .. #all .. " objek")

    -- controlData referensi (dari instans InputSampler)
    local controlData
    do
        local cls
        local okGLM, mods = pcall(getloadedmodules)
        if okGLM and type(mods) == "table" then
            for _, m in ipairs(mods) do
                if m.Name == "InputSampler" then
                    local ok, r = pcall(require, m)
                    if ok and type(r) == "table" then cls = r end
                    break
                end
            end
        end
        if cls then
            dumpFn("InputSampler.Update (class)", cls.Update, 30)
            for _, v in ipairs(all) do
                if type(v) == "table" and getmetatable(v) == cls then
                    controlData = v.controlData
                    break
                end
            end
        end
    end

    local want = { tryBreak = true, tryPlant = true, tryPlace = true }
    local doneN, doneCD = {}, 0
    for _, v in ipairs(all) do
        if type(v) == "function" then
            local skip = false
            if isexecutorclosure then
                local okE, isE = pcall(isexecutorclosure, v)
                if okE and isE then skip = true end
            end
            if not skip then
                local nm = fnName(v)
                if want[nm] and not doneN[nm] then
                    doneN[nm] = true
                    dumpFn(nm, v, 45)
                end
                if controlData and doneCD < 4 and getupvalues then
                    local okU, ups = pcall(getupvalues, v)
                    if okU and type(ups) == "table" then
                        for _, u in pairs(ups) do
                            if u == controlData then
                                doneCD = doneCD + 1
                                dumpFn("pemegang-controlData: " .. nm, v, 30)
                                break
                            end
                        end
                    end
                end
            end
        end
        if doneN.tryBreak and doneN.tryPlant and doneN.tryPlace and doneCD >= 1 then break end
    end
    for nm in pairs(want) do
        if not doneN[nm] then add("FN " .. nm .. ": TIDAK KETEMU by name") end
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
