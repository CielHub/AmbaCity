-- GROWCITY PROBE v19: state seleksi tinggal di mana? + TES TANAM LIVE 1 seed.
-- Jalanin di world farm, berdiri di lahan kosong. Panel + print + setclipboard.
-- CATATAN: probe ini BENERAN menanam 1 Cave Background Seed buat bukti.
local out = {}
local function add(s) out[#out + 1] = tostring(s) end
add("== GROWCITY PROBE v19 ==")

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
add("getgc: " .. #all .. " objek")

-- panen tryUse -> tryPlant/tryPlace/backpack + world + aktor + inventory + TreeRenderer
local tryPlant, tryPlace, backpack, world, inv, trInst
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

local SEED = 15 -- Cave Background Seed (probe v18)
local selFn = backpack and rawget(backpack, "onItemSelected")
local cells = backpack and rawget(backpack, "cells")
local function selState(tag)
    if not backpack then add("  " .. tag .. ": backpack tidak ada") return end
    local idx = rawget(backpack, "index")
    local cid = nil
    if type(cells) == "table" and idx ~= nil then
        local c = cells[idx]
        if type(c) == "table" then cid = rawget(c, "id") end
    end
    add("  " .. tag .. ": index=" .. tostring(idx) .. " itemDiIndex=" .. tostring(cid))
end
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

if selFn and type(cells) == "table" then
    selState("awal")
    local okA = pcall(selFn, 5)
    add("coba sel(5) [indeks cell seed]: ok=" .. tostring(okA))
    selState("sesudah sel(5)")
    local okB = pcall(selFn, SEED)
    add("coba sel(15) [id item]: ok=" .. tostring(okB))
    selState("sesudah sel(15)")
    local okC = pcall(selFn, cells[5])
    add("coba sel(cell[5]) [tabel cell]: ok=" .. tostring(okC))
    selState("sesudah sel(cell)")
    -- kembalikan seleksi ke cell seed (indeks 5) buat tes tanam
    pcall(selFn, 5)
    selState("final buat tes tanam")
else
    add("uji seleksi dilewati (selFn/cells tidak lengkap)")
end

-- TES TANAM LIVE
if tryPlant and world and actor then
    local px, py = math.floor(actor.x), math.floor(actor.y)
    local function fgAt(x, y)
        local row = world.fg[y]
        return (row and row[x]) or 0
    end
    local function bgAt(x, y)
        local row = world.bg[y]
        return (row and row[x]) or 0
    end
    local cands = { {0, 0}, {-1, 0}, {1, 0}, {-2, 0}, {2, 0}, {-1, 1}, {0, 1}, {1, 1}, {-1, -1}, {0, -1}, {1, -1} }
    local tx, ty
    for _, d in ipairs(cands) do
        local cx, cy = px + d[1], py + d[2]
        if fgAt(cx, cy) == 0 and (fgAt(cx, cy + 1) ~= 0 or bgAt(cx, cy + 1) ~= 0) then
            tx, ty = cx, cy
            break
        end
    end
    add("posisi aktor: " .. px .. "," .. py .. " | tile tanam: " .. tostring(tx) .. "," .. tostring(ty))
    if tx then
        add("sebelum: seed di tas=" .. countSeed() .. " pohon terdaftar=" .. treeCount() .. " fg target=" .. fgAt(tx, ty))
        local okP, errP = pcall(tryPlant, tx, ty)
        add("tryPlant(" .. tx .. "," .. ty .. "): ok=" .. tostring(okP) .. (okP and "" or (" err=" .. tostring(errP):sub(1, 80))))
        task.wait(0.9)
        add("sesudah: seed di tas=" .. countSeed() .. " pohon terdaftar=" .. treeCount() .. " fg target=" .. fgAt(tx, ty))
        if trInst then
            local t = rawget(trInst, "trees")
            local e = type(t) == "table" and t[ty * world.w + tx]
            if type(e) == "table" then
                add("entri pohon baru: id=" .. tostring(rawget(e, "id")) .. " p=" .. tostring(rawget(e, "p")))
            else
                add("entri pohon di target: tidak ada")
            end
        end
    else
        add("tidak ada tile tanam valid di sekitar aktor (berdiri di lahan kosong dulu)")
    end
else
    add("tes tanam dilewati (tryPlant/world/aktor tidak lengkap)")
end

add("== PROBE v19 SELESAI ==")
show()
