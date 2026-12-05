-- GROWCITY PROBE v22: matriks tes tanam. Empat percobaan berurutan, berhenti
-- di yang pertama berhasil — buat isolasi state apa yang tryPlant butuhkan:
--   0 kontrol (state apa adanya) | 1 index saja (cara v1.0.12)
--   2 index+cur+target | 3 tap beneran (fire koneksi tombol cell seed)
-- Jalanin di world farm, berdiri di lahan kosong, quickbar TERLIHAT.
-- Panel + print + setclipboard.
local out = {}
local function add(s) out[#out + 1] = tostring(s) end
add("== GROWCITY PROBE v22 ==")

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

local tryPlant, backpack, world, inv, trInst
local actor, actorNow = nil, -1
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
                            if okN2 and nm2 == "tryPlant" then tryPlant = u end
                        elseif type(u) == "table" and type(rawget(u, "onItemSelected")) == "function" then
                            backpack = u
                        end
                    end
                end
            end
        end
    elseif type(v) == "table" then
        if not world and type(rawget(v, "fg")) == "table" and type(rawget(v, "bg")) == "table"
            and type(rawget(v, "w")) == "number" and type(rawget(v, "h")) == "number" then
            world = v
        end
        if not inv and type(rawget(v, "counts")) == "table" and type(rawget(v, "order")) == "table"
            and type(rawget(v, "capacity")) == "number" then
            inv = v
        end
        if not trInst and type(rawget(v, "trees")) == "table"
            and (rawget(v, "throws") ~= nil or rawget(v, "visuals") ~= nil or rawget(v, "container") ~= nil) then
            trInst = v
        end
        if rawget(v, "userId") == LP.UserId and type(rawget(v, "api")) == "table"
            and type(rawget(v, "x")) == "number" and type(rawget(v, "y")) == "number" then
            local nw = rawget(v, "now")
            if type(nw) ~= "number" or nw >= actorNow then
                actor, actorNow = v, (type(nw) == "number" and nw or 0)
            end
        end
    end
end
add("tryPlant=" .. tostring(tryPlant ~= nil) .. " backpack=" .. tostring(backpack ~= nil)
    .. " world=" .. tostring(world ~= nil) .. " inv=" .. tostring(inv ~= nil)
    .. " trInst=" .. tostring(trInst ~= nil) .. " aktor=" .. tostring(actor ~= nil))

local SEED = 15 -- Cave Background Seed
local cells = backpack and rawget(backpack, "cells")
local seedCell
if type(cells) == "table" then
    local parts = {}
    for ci, c in pairs(cells) do
        if type(c) == "table" and rawget(c, "id") ~= nil then
            parts[#parts + 1] = tostring(ci) .. "=" .. tostring(rawget(c, "id"))
            if rawget(c, "id") == SEED then seedCell = ci end
        end
    end
    table.sort(parts)
    add("cells: " .. table.concat(parts, " "))
end
add("state awal: index=" .. tostring(backpack and rawget(backpack, "index"))
    .. " cur=" .. tostring(backpack and rawget(backpack, "cur"))
    .. " target=" .. tostring(backpack and rawget(backpack, "target"))
    .. " seedCell=" .. tostring(seedCell))

local function countSeed()
    if inv then local c = rawget(inv, "counts") return (type(c) == "table" and c[SEED]) or 0 end
    return -1
end
local function treeCount()
    if not trInst then return -1 end
    local t = rawget(trInst, "trees")
    if type(t) ~= "table" then return -1 end
    local n = 0
    for _ in pairs(t) do n += 1 end
    return n
end

if tryPlant and world and actor and seedCell then
    local px, py = math.floor(actor.x), math.floor(actor.y)
    local function fgAt(x, y)
        local row = world.fg[y]
        return (row and row[x]) or 0
    end
    local function bgAt(x, y)
        local row = world.bg[y]
        return (row and row[x]) or 0
    end
    local tiles = {}
    local offs = { {0, 0}, {-1, 0}, {1, 0}, {-2, 0}, {2, 0}, {-1, 1}, {0, 1}, {1, 1}, {-2, 1}, {2, 1}, {-1, -1}, {0, -1}, {1, -1} }
    for _, d in ipairs(offs) do
        local cx, cy = px + d[1], py + d[2]
        if fgAt(cx, cy) == 0 and (fgAt(cx, cy + 1) ~= 0 or bgAt(cx, cy + 1) ~= 0) then
            tiles[#tiles + 1] = { cx, cy }
        end
    end
    add("aktor " .. px .. "," .. py .. " | tile tanam tersedia: " .. #tiles)

    local used = 0
    local function attempt(tag, setup)
        if countSeed() <= 0 then add(tag .. ": dilewati (seed habis)") return false end
        used += 1
        local t = tiles[used]
        if not t then add(tag .. ": dilewati (tile habis)") return false end
        if setup then pcall(setup) end
        task.wait(0.3)
        local s0, n0 = countSeed(), treeCount()
        local okP = pcall(tryPlant, t[1], t[2])
        task.wait(0.9)
        local s1, n1 = countSeed(), treeCount()
        local grew = (n1 > n0) or (fgAt(t[1], t[2]) == SEED) or (s1 < s0)
        add(tag .. " @(" .. t[1] .. "," .. t[2] .. "): pcall=" .. tostring(okP)
            .. " seed " .. s0 .. "->" .. s1 .. " pohon " .. n0 .. "->" .. n1
            .. " fg=" .. fgAt(t[1], t[2]) .. " => " .. (grew and "BERHASIL" or "GAGAL"))
        return grew
    end

    local done = attempt("0 kontrol (state apa adanya)", nil)
    if not done then
        done = attempt("1 index saja", function() backpack.index = seedCell end)
    end
    if not done then
        done = attempt("2 index+cur+target", function()
            backpack.index = seedCell
            backpack.cur = SEED
            backpack.target = SEED
        end)
    end
    if not done then
        attempt("3 tap beneran (fire koneksi tombol)", function()
            local cell = cells[seedCell]
            local btn = type(cell) == "table" and rawget(cell, "button")
            if btn then
                local fired = false
                if getconnections then
                    for _, sig in ipairs({ "Activated", "MouseButton1Click" }) do
                        local okS, conns = pcall(getconnections, btn[sig])
                        if okS and type(conns) == "table" then
                            for _, cn in ipairs(conns) do
                                if cn and cn.Fire then pcall(function() cn:Fire() end) fired = true end
                            end
                        end
                    end
                end
                if not fired then
                    local okV, vim = pcall(function() return game:GetService("VirtualInputManager") end)
                    if okV and vim then
                        local okP2, pos, size = pcall(function() return btn.AbsolutePosition, btn.AbsoluteSize end)
                        if okP2 and pos and size then
                            local cx, cy = pos.X + size.X / 2, pos.Y + size.Y / 2
                            vim:SendMouseButtonEvent(cx, cy, 0, true, game, 0)
                            task.wait(0.1)
                            vim:SendMouseButtonEvent(cx, cy, 0, false, game, 0)
                        end
                    end
                end
            end
        end)
    end
    add("state akhir: index=" .. tostring(rawget(backpack, "index"))
        .. " cur=" .. tostring(rawget(backpack, "cur"))
        .. " target=" .. tostring(rawget(backpack, "target")))
else
    add("matriks dilewati (komponen tidak lengkap / seed tidak ada di quickbar)")
end

add("== PROBE v22 SELESAI ==")
show()
