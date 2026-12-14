--[[
    White Texture Pack
    loadstring(game:HttpGet("YOUR_RAW_GITHUB_LINK"))()
    Needs an executor with: writefile, isfile, makefolder, isfolder, getcustomasset
]]

print("[WhitePack] starting...")

local RULES = {
    { name = "arena -> white chain tiles", ids = { 7658055825 }, mode = "cdn", enabled = true, url = "https://raw.githubusercontent.com/abdulkhaliqhector-commits/WhitePack/main/arena_white.png" },
}

------------------------------------------------------------------------
-- Setup
------------------------------------------------------------------------
local HttpService = game:GetService("HttpService")
local FOLDER = "WhitePack"

local getasset = getcustomasset or getsynasset
assert(getasset and writefile and isfile, "Your executor needs getcustomasset + writefile + isfile")
if makefolder and isfolder and not isfolder(FOLDER) then makefolder(FOLDER) end

local cache = {}
local function fetch(url)
    if cache[url] ~= nil then return cache[url] end
    local fname = FOLDER .. "/" .. url:gsub("^https?://", ""):gsub("[^%w%.%-_]", "_")
    local ok = isfile(fname)
    if not ok then
        local s, data = pcall(game.HttpGet, game, url)
        if s and data and #data > 0 then
            writefile(fname, data)
            ok = true
        else
            warn("[WhitePack] download failed: " .. url)
        end
    end
    local asset = false
    if ok then
        local s, a = pcall(getasset, fname)
        if s then asset = a end
    end
    cache[url] = asset
    return asset
end

------------------------------------------------------------------------
-- Build ID -> replacement map (fonts handled separately)
------------------------------------------------------------------------
local MAP = {}           -- [idString] = new content ("" = remove)
local fontRegularUrl, fontBoldUrl

for _, rule in ipairs(RULES) do
    if rule.enabled then
        local url = rule.url
        if url and (url:lower():match("%.otf$") or url:lower():match("%.ttf$")) then
            if url:find("Bold") then fontBoldUrl = url else fontRegularUrl = url end
        else
            local new
            if rule.mode == "id" or not url then
                new = ""
            else
                new = fetch(url)
            end
            if new then
                for _, id in ipairs(rule.ids) do
                    MAP[string.format("%.0f", id)] = new
                end
            end
        end
    end
end

------------------------------------------------------------------------
-- Fonts
------------------------------------------------------------------------
local FONT_FAMILY
if fontRegularUrl or fontBoldUrl then
    local reg = fontRegularUrl and fetch(fontRegularUrl)
    local bold = fontBoldUrl and fetch(fontBoldUrl)
    reg = reg or bold; bold = bold or reg
    if reg then
        local json = HttpService:JSONEncode({
            name = "MinecraftPack",
            faces = {
                { name = "Regular", weight = 400, style = "normal", assetId = reg },
                { name = "Bold",    weight = 700, style = "normal", assetId = bold },
            },
        })
        local path = FOLDER .. "/MinecraftPack.json"
        writefile(path, json)
        local s, a = pcall(getasset, path)
        if s then FONT_FAMILY = a end
    end
end

local function swapFont(obj)
    if not FONT_FAMILY then return end
    local ok, face = pcall(function() return obj.FontFace end)
    if not ok or not face then return end
    if face.Family == FONT_FAMILY then return end
    if not face.Family:lower():find("rubik") then return end
    local w = face.Weight.Value
    local bold = (w >= 600) or face.Style == Enum.FontStyle.Italic
    pcall(function()
        obj.FontFace = Font.new(FONT_FAMILY, bold and Enum.FontWeight.Bold or Enum.FontWeight.Regular, Enum.FontStyle.Normal)
    end)
end

------------------------------------------------------------------------
-- Property scanning
------------------------------------------------------------------------
local PROPS = {
    Sound           = { "SoundId" },
    ImageLabel      = { "Image" },
    ImageButton     = { "Image", "HoverImage", "PressedImage" },
    Decal           = { "Texture" },
    Texture         = { "Texture" },
    MeshPart        = { "TextureID", "MeshId" },
    SpecialMesh     = { "MeshId", "TextureId" },
    FileMesh        = { "MeshId", "TextureId" },
    ParticleEmitter = { "Texture" },
    Beam            = { "Texture" },
    Trail           = { "Texture" },
    Sky             = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "SunTextureId", "MoonTextureId" },
}
local TEXT = { TextLabel = true, TextButton = true, TextBox = true }

local function idOf(str)
    if type(str) ~= "string" or str == "" then return nil end
    return str:match("rbxassetid://(%d+)") or str:match("[?&]id=(%d+)") or str:match("^(%d+)$")
end

local function setProp(obj, prop, value)
    if pcall(function() obj[prop] = value end) then return end
    if sethiddenproperty then pcall(sethiddenproperty, obj, prop, value) end
end

local function applyProp(obj, prop)
    local ok, cur = pcall(function() return obj[prop] end)
    if not ok then return end
    local id = idOf(cur)
    local new = id and MAP[id]
    if new ~= nil and new ~= cur then
        setProp(obj, prop, new)
    end
end

local hooked = setmetatable({}, { __mode = "k" })

local function handle(obj)
    local props = PROPS[obj.ClassName]
    if props then
        for _, p in ipairs(props) do applyProp(obj, p) end
        if not hooked[obj] then
            hooked[obj] = true
            for _, p in ipairs(props) do
                pcall(function()
                    obj:GetPropertyChangedSignal(p):Connect(function() applyProp(obj, p) end)
                end)
            end
        end
    elseif TEXT[obj.ClassName] and FONT_FAMILY then
        swapFont(obj)
        if not hooked[obj] then
            hooked[obj] = true
            obj:GetPropertyChangedSignal("FontFace"):Connect(function() swapFont(obj) end)
        end
    end
end

local function scan(root)
    local ok, list = pcall(root.GetDescendants, root)
    if not ok then return end
    for _, obj in ipairs(list) do pcall(handle, obj) end
    root.DescendantAdded:Connect(function(obj)
        task.defer(pcall, handle, obj)
    end)
end

scan(game)
pcall(scan, game:GetService("CoreGui"))

print(("[WhitePack] loaded - %d asset IDs mapped, fonts: %s"):format(
    (function() local n = 0 for _ in pairs(MAP) do n += 1 end return n end)(),
    FONT_FAMILY and "on" or "off"))
