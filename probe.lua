-- GrowCity Probe v6 -- berburu lapisan input & aksi:
-- 1) isi tabel 'api' milik aktor pemain lokal (65 kunci)
-- 2) field tabel di aktor (mana yang motion-state: pressed/movingX)
-- 3) instans InputSampler
-- 4) fungsi game yang memegang ActionRemote sebagai upvalue (kandidat
--    fungsi punch/place) + fungsi yang memegang aktor sebagai upvalue
-- 5) kunci modul WorldInteractions, DropBox, DropRenderer
-- Jalanin SAAT di dalam world. Hasil: panel + otomatis disalin ke clipboard.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
local Shared = ReplicatedStorage:FindFirstChild("Shared")
local Remotes = ReplicatedStorage:FindFirstChild("Remotes") or ReplicatedStorage:FindFirstChild("WorldRemotes")
local ActionRemote = Remotes and Remotes:FindFirstChild("ActionRemote")

local lines = {}
local function add(s) table.insert(lines, tostring(s)) end
add("== GROWCITY PROBE v6 ==")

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
    local nm = (ok and info) or ""
    local ok2, src = pcall(debug.info, fn, "s")
    if ok2 and type(src) == "string" then
        src = src:match("([^/\\]+)$") or src
        return (nm ~= "" and nm or "?") .. " @" .. src
    end
    return nm ~= "" and nm or "?"
end

if not getgc then
    add("getgc: TIDAK ADA")
else
    local okG, all = pcall(getgc, true)
    if not okG or type(all) ~= "table" then all = {} end
    add("getgc: " .. #all .. " objek | ActionRemote: " .. tostring(ActionRemote ~= nil))

    -- aktor lokal
    local actor
    for _, v in ipairs(all) do
        if type(v) == "table" and rawget(v, "userId") == LocalPlayer.UserId
            and type(rawget(v, "api")) == "table"
            and type(rawget(v, "x")) == "number" and type(rawget(v, "vx")) == "number" then
            actor = v
            break
        end
    end
    if actor then
        add("AKTOR: " .. keyDump(actor, 40))
        add("AKTOR.api: " .. keyDump(actor.api, 70))
        for k, v in pairs(actor) do
            if type(v) == "table" and v ~= actor.api then
                add("AKTOR." .. tostring(k) .. ": " .. keyDump(v, 26))
            end
        end
    else
        add("AKTOR: tidak ketemu")
    end

    -- instans InputSampler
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
            local n = 0
            for _, v in ipairs(all) do
                if type(v) == "table" and getmetatable(v) == cls then
                    n = n + 1
                    if n <= 3 then add("InputSampler#" .. n .. ": " .. keyDump(v, 30)) end
                end
            end
            add("instans InputSampler: " .. n)
        else
            add("InputSampler: class tidak bisa di-require")
        end
    end

    -- fungsi yang memegang ActionRemote / aktor sebagai upvalue
    if getupvalues then
        local nAR, nAct = 0, 0
        for _, v in ipairs(all) do
            if type(v) == "function" then
                local skip = false
                if isexecutorclosure then
                    local okE, isE = pcall(isexecutorclosure, v)
                    if okE and isE then skip = true end
                end
                if not skip then
                    local okU, ups = pcall(getupvalues, v)
                    if okU and type(ups) == "table" then
                        local hasAR, hasAct = false, false
                        for _, u in pairs(ups) do
                            if ActionRemote and u == ActionRemote then hasAR = true end
                            if actor and u == actor then hasAct = true end
                        end
                        if hasAR and nAR < 10 then
                            nAR = nAR + 1
                            add("FN ActionRemote " .. nAR .. ": " .. fnName(v))
                            -- konstanta string yang menarik
                            if getconstants then
                                local okC, cs = pcall(getconstants, v)
                                if okC and type(cs) == "table" then
                                    local hits = {}
                                    for _, c in ipairs(cs) do
                                        if type(c) == "string" and #c <= 24 then
                                            local lc = c:lower()
                                            if lc:find("punch") or lc:find("place") or lc:find("hit")
                                                or lc:find("tile") or lc:find("break") or lc:find("action")
                                                or lc:find("drop") or lc:find("plant") or lc:find("harvest") then
                                                table.insert(hits, c)
                                            end
                                        end
                                    end
                                    if #hits > 0 then add("    konstanta: " .. table.concat(hits, ", ")) end
                                end
                            end
                        end
                        if hasAct and nAct < 10 then
                            nAct = nAct + 1
                            add("FN aktor " .. nAct .. ": " .. fnName(v))
                        end
                    end
                end
            end
        end
        add("fungsi pegang ActionRemote: " .. nAR .. " | pegang aktor: " .. nAct)
    else
        add("getupvalues: TIDAK ADA")
    end
end

-- modul interaksi & drop
do
    local byName = {}
    local okGLM, mods = pcall(getloadedmodules)
    if okGLM and type(mods) == "table" then
        for _, m in ipairs(mods) do byName[m.Name] = m end
    end
    for _, nm in ipairs({ "WorldInteractions", "DropBox", "DropRenderer" }) do
        local m = (Shared and Shared:FindFirstChild(nm)) or byName[nm]
        if m then
            local ok, r = pcall(require, m)
            if ok and type(r) == "table" then
                add("MOD " .. nm .. ": " .. keyDump(r, 36))
            else
                add("MOD " .. nm .. ": require gagal")
            end
        else
            add("MOD " .. nm .. ": tidak ada")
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
