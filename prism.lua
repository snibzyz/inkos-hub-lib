-- ==============================================================================
-- INKOS UI // Sleek Charcoal & Tangerine UI System for Roblox (Luau)
-- Hosted cleanly via snibzyz/inkos-hub-lib (prism.lua)
-- ==============================================================================

local genv = (getgenv and getgenv()) or _G
for _, oldKey in ipairs({ "__INKOSPrism", "__TwoKPrism" }) do
    if genv[oldKey] then
        pcall(function()
            genv[oldKey]:Destroy()
        end)
        genv[oldKey] = nil
    end
end

local CoreGui = game:GetService("CoreGui")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local StatsService = game:GetService("Stats")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")

local localPlayer = Players.LocalPlayer
local IS_TOUCH = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local PlayerGui = localPlayer and localPlayer:FindFirstChildOfClass("PlayerGui")

local function tryGetHui(): Instance?
    local gethuiFn = (genv and genv.gethui) or _G.gethui
    if typeof(gethuiFn) == "function" then
        local ok, res = pcall(gethuiFn)
        if ok and typeof(res) == "Instance" then
            return res
        end
    end
    return nil
end

local HUI = tryGetHui()

local STALE_GUI_NAMES = { INKOSPrism = true, TwoKPrism = true }
local STALE_BLUR_NAMES = { INKOSPrismFrost = true, TwoKPrismFrost = true }

for _, containerParent in ipairs({ HUI, CoreGui, PlayerGui }) do
    if containerParent then
        pcall(function()
            for _, child in ipairs(containerParent:GetChildren()) do
                if STALE_GUI_NAMES[child.Name] and child:IsA("ScreenGui") then
                    child:Destroy()
                end
            end
        end)
    end
end

pcall(function()
    for _, child in ipairs(Lighting:GetChildren()) do
        if STALE_BLUR_NAMES[child.Name] and child:IsA("BlurEffect") then
            child:Destroy()
        end
    end
end)

-- ------------------------------------------------------------------------------
-- Maid Utility
-- ------------------------------------------------------------------------------
local Maid = {}
Maid.__index = Maid

function Maid.new()
    return setmetatable({ _tasks = {} }, Maid)
end

function Maid:GiveTask(taskItem)
    table.insert(self._tasks, taskItem)
    return taskItem
end

function Maid:DoCleaning()
    for i = #self._tasks, 1, -1 do
        local taskItem = self._tasks[i]
        self._tasks[i] = nil
        if typeof(taskItem) == "RBXScriptConnection" then
            taskItem:Disconnect()
        elseif typeof(taskItem) == "Instance" then
            taskItem:Destroy()
        elseif typeof(taskItem) == "function" then
            pcall(taskItem)
        elseif typeof(taskItem) == "thread" then
            pcall(task.cancel, taskItem)
        elseif typeof(taskItem) == "table" and type(taskItem.Destroy) == "function" then
            pcall(function()
                taskItem:Destroy()
            end)
        end
    end
end

function Maid:Destroy()
    self:DoCleaning()
end

local mainMaid = Maid.new()

-- ------------------------------------------------------------------------------
-- Executor Capability Helpers & Font System (Sarabun Primary)
-- ------------------------------------------------------------------------------
local readfileFn = typeof(readfile) == "function" and readfile or nil
local writefileFn = typeof(writefile) == "function" and writefile or nil
local isfileFn = typeof(isfile) == "function" and isfile or nil
local makefolderFn = typeof(makefolder) == "function" and makefolder or nil
local isfolderFn = typeof(isfolder) == "function" and isfolder or nil
local listfilesFn = typeof(listfiles) == "function" and listfiles or nil
local delfileFn = typeof(delfile) == "function" and delfile or nil
local setclipboardFn = typeof(setclipboard) == "function" and setclipboard or nil
local getcustomassetFn = typeof(getcustomasset) == "function" and getcustomasset or nil

local SARABUN_CACHE = {}
local function getSarabunFont(weight: Enum.FontWeight): Font?
    local cached = SARABUN_CACHE[weight]
    if cached ~= nil then
        return cached or nil
    end
    local ok, fontObj = pcall(function()
        return Font.fromName("Sarabun", weight)
    end)
    if ok and typeof(fontObj) == "Font" then
        SARABUN_CACHE[weight] = fontObj
        return fontObj
    end
    local okJson, jsonFont = pcall(function()
        return Font.new("rbxasset://fonts/families/Sarabun.json", weight, Enum.FontStyle.Normal)
    end)
    if okJson and typeof(jsonFont) == "Font" then
        SARABUN_CACHE[weight] = jsonFont
        return jsonFont
    end
    SARABUN_CACHE[weight] = false
    return nil
end

local function applySarabun(obj: GuiObject, weight: Enum.FontWeight?)
    local w = weight or Enum.FontWeight.Medium
    local face = getSarabunFont(w)
    if face then
        local ok = pcall(function()
            (obj :: any).FontFace = face
        end)
        if ok then
            return
        end
    end
    pcall(function()
        if w == Enum.FontWeight.Bold or w == Enum.FontWeight.ExtraBold then
            (obj :: any).Font = Enum.Font.GothamBold
        elseif w == Enum.FontWeight.SemiBold then
            (obj :: any).Font = Enum.Font.GothamSemibold
        else
            (obj :: any).Font = Enum.Font.Gotham
        end
    end)
end

-- ------------------------------------------------------------------------------
-- Parent Selection & ScreenGui Initialization
-- ------------------------------------------------------------------------------
local targetParent: Instance? = nil
if HUI then
    local okHui = pcall(function()
        local probe = Instance.new("Folder")
        probe.Parent = HUI
        probe:Destroy()
        targetParent = HUI
    end)
    if not okHui then
        targetParent = nil
    end
end

if not targetParent then
    local okCore = pcall(function()
        local probe = Instance.new("Folder")
        probe.Parent = CoreGui
        probe:Destroy()
        targetParent = CoreGui
    end)
    if not okCore then
        targetParent = PlayerGui
    end
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "INKOSPrism"
screenGui.IgnoreGuiInset = true
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 9999
screenGui.Parent = targetParent
mainMaid:GiveTask(screenGui)

local camera = workspace.CurrentCamera
local guiInset = Vector2.new(0, 0)
pcall(function()
    local topLeft = GuiService:GetGuiInset()
    guiInset = topLeft
end)

local blurEffect = Instance.new("BlurEffect")
blurEffect.Name = "INKOSPrismFrost"
blurEffect.Size = 0
blurEffect.Parent = Lighting
mainMaid:GiveTask(blurEffect)

-- ------------------------------------------------------------------------------
-- Brand Palette & Persistent Settings
-- ------------------------------------------------------------------------------
local SAVE_FOLDER = "INKOSPrism"
local SAVE_PATH = SAVE_FOLDER .. "/settings.json"
local LOGO_URL = "https://raw.githubusercontent.com/snibzyz/inkos-hub-lib/main/inkos-mark-white.png"
local LOGO_LOCAL_PATH = SAVE_FOLDER .. "/inkos-mark-white-v4.png"

local function ensureFolder(path: string)
    if not makefolderFn then
        return
    end
    pcall(function()
        if not (isfolderFn and isfolderFn(path)) then
            makefolderFn(path)
        end
    end)
end

local cachedLogoUri: string? = nil
local logoLoading = false
local logoCallbacks: { (string) -> () } = {}

local function requestINKOSLogoUri(cb: (string) -> ())
    if cachedLogoUri and cachedLogoUri ~= "" then
        pcall(cb, cachedLogoUri)
        return
    end
    table.insert(logoCallbacks, cb)
    if logoLoading or not (getcustomassetFn and writefileFn and isfileFn) then
        return
    end
    logoLoading = true
    task.spawn(function()
        local ok, assetUri = pcall(function()
            ensureFolder(SAVE_FOLDER)
            if not isfileFn(LOGO_LOCAL_PATH) then
                local rawBytes = game:HttpGet(LOGO_URL)
                if type(rawBytes) == "string" and #rawBytes > 128 then
                    writefileFn(LOGO_LOCAL_PATH, rawBytes)
                end
            end
            if isfileFn(LOGO_LOCAL_PATH) then
                return getcustomassetFn(LOGO_LOCAL_PATH)
            end
            return nil
        end)
        if ok and type(assetUri) == "string" and assetUri ~= "" then
            cachedLogoUri = assetUri
            for _, callback in ipairs(logoCallbacks) do
                pcall(callback, assetUri)
            end
        end
        table.clear(logoCallbacks)
        logoLoading = false
    end)
end

local saved: { [string]: any } = {}
pcall(function()
    if isfileFn and readfileFn and isfileFn(SAVE_PATH) then
        local decoded = HttpService:JSONDecode(readfileFn(SAVE_PATH))
        if type(decoded) == "table" then
            saved = decoded
        end
    end
end)

-- Base Charcoal / Black / Grey / White / INKREALM Orange tokens
local PALETTE = {
    WindowBg = Color3.fromRGB(16, 16, 18),      -- #101012 Obsidian Charcoal
    HeaderBg = Color3.fromRGB(22, 22, 25),      -- #161619 Header & Tab Rail
    CardBg = Color3.fromRGB(26, 26, 30),        -- #1A1A1E Section Card
    InputBg = Color3.fromRGB(13, 13, 15),       -- #0D0D0F Deep Input Field
    ControlBg = Color3.fromRGB(34, 34, 39),     -- #222227 Pill / Button Surface
    TrackBg = Color3.fromRGB(48, 48, 54),       -- #303036 Slider Track
    Border = Color3.fromRGB(44, 44, 50),        -- #2C2C32 Subtle Grey Rim
    BorderBright = Color3.fromRGB(68, 68, 76),  -- #44444C Hover Grey Rim
    TextPrimary = Color3.fromRGB(244, 244, 246),-- #F4F4F6 Crisp White
    TextSecondary = Color3.fromRGB(178, 180, 186), -- #B2B4BA Cool Silver-Grey
    TextMuted = Color3.fromRGB(124, 126, 134),  -- #7C7E86 Muted Grey
    White = Color3.fromRGB(255, 255, 255),
    Black = Color3.fromRGB(10, 10, 12),
    Green = Color3.fromRGB(52, 211, 153),
    Red = Color3.fromRGB(239, 68, 68),
}

local Themes = {
    Orange = {
        C1 = Color3.fromRGB(250, 104, 11),  -- #FA680B INKREALM Tangerine
        C2 = Color3.fromRGB(255, 145, 0),   -- #FF9100 INKREALM Amber
        C3 = Color3.fromRGB(204, 206, 212), -- Cool Metallic Grey/Silver
    },
    Mono = {
        C1 = Color3.fromRGB(244, 244, 246),
        C2 = Color3.fromRGB(184, 186, 192),
        C3 = Color3.fromRGB(244, 244, 246),
    },
    Ice = {
        C1 = Color3.fromRGB(96, 195, 255),
        C2 = Color3.fromRGB(165, 135, 255),
        C3 = Color3.fromRGB(216, 224, 236),
    },
    Ember = {
        C1 = Color3.fromRGB(255, 122, 69),
        C2 = Color3.fromRGB(239, 68, 68),
        C3 = Color3.fromRGB(255, 186, 102),
    },
}

local CONFIG = {
    Title = "INKOS",
    Sub = "",
    Theme = "Orange",
    ToggleKey = Enum.KeyCode.RightAlt,
}

local function buildColorSequence(theme)
    return ColorSequence.new({
        ColorSequenceKeypoint.new(0, theme.C1),
        ColorSequenceKeypoint.new(0.55, theme.C2),
        ColorSequenceKeypoint.new(1, theme.C3),
    })
end

local savedToggleKey: Enum.KeyCode? = nil
if type(saved.ToggleKey) == "string" then
    pcall(function()
        savedToggleKey = Enum.KeyCode:FromName(saved.ToggleKey)
    end)
end

local UI: { [string]: any } = {
    Visible = false,
    _handlesAltToggle = true,
    Frost = tonumber(saved.Frost) or 0,
    TintAlpha = math.clamp(tonumber(saved.TintAlpha) or 0.04, 0, 0.45),
    Parallax = saved.Parallax ~= false,
    ToggleKey = savedToggleKey or CONFIG.ToggleKey,
    CurrentThemeName = Themes[saved.Theme] and saved.Theme or CONFIG.Theme,
    _configRegistry = {},
    _configOrder = {},
}

local BASE_WIDTH = IS_TOUCH and 680 or 800
local BASE_HEIGHT = IS_TOUCH and 480 or 540
local MIN_WIDTH = 560
local MIN_HEIGHT = 380

local function getViewportSize(): Vector2
    camera = workspace.CurrentCamera
    if camera then
        return camera.ViewportSize
    end
    return Vector2.new(1280, 720)
end

local function computeRecommendedScale(vp: Vector2): number
    if IS_TOUCH then
        return 1.0
    end
    local raw = math.min((vp.X * 0.48) / BASE_WIDTH, (vp.Y * 0.60) / BASE_HEIGHT)
    return math.clamp(math.floor(raw * 20 + 0.5) / 20, 0.85, 1.50)
end

local hasSavedScale = tonumber(saved.ScaleVer) == 3 and tonumber(saved.UserScale) ~= nil
local initialScale = hasSavedScale and tonumber(saved.UserScale) or computeRecommendedScale(getViewportSize())
local userScaleMultiplier = math.clamp(initialScale :: number, 0.50, 1.75)
local currentTheme = Themes[UI.CurrentThemeName]
local currentColorSequence = buildColorSequence(currentTheme)

local useCustomSize = tonumber(saved.WinSizeVer) == 2
local currentWinSize = Vector2.new(
    math.max(MIN_WIDTH, (useCustomSize and tonumber(saved.WinW)) or BASE_WIDTH),
    math.max(MIN_HEIGHT, (useCustomSize and tonumber(saved.WinH)) or BASE_HEIGHT)
)
local containerPos = Vector2.new(tonumber(saved.PosX) or 0, tonumber(saved.PosY) or 0)
local orbPos = Vector2.new(tonumber(saved.OrbX) or 74, tonumber(saved.OrbY) or 190)

local saveQueued = false
local function saveSettings()
    if saveQueued or not writefileFn then
        return
    end
    saveQueued = true
    task.delay(0.45, function()
        saveQueued = false
        pcall(function()
            ensureFolder(SAVE_FOLDER)
            writefileFn(SAVE_PATH, HttpService:JSONEncode({
                Theme = UI.CurrentThemeName,
                Frost = UI.Frost,
                TintAlpha = UI.TintAlpha,
                Parallax = UI.Parallax,
                ToggleKey = UI.ToggleKey.Name,
                UserScale = userScaleMultiplier,
                ScaleVer = 3,
                WinSizeVer = 2,
                WinW = currentWinSize.X,
                WinH = currentWinSize.Y,
                PosX = containerPos.X,
                PosY = containerPos.Y,
                OrbX = orbPos.X,
                OrbY = orbPos.Y,
            }))
        end)
    end)
end

local accentCallbacks = {}
local function RegisterAccent(callback)
    table.insert(accentCallbacks, callback)
    pcall(callback, currentTheme, currentColorSequence)
    return function()
        local idx = table.find(accentCallbacks, callback)
        if idx then
            table.remove(accentCallbacks, idx)
        end
    end
end

function UI:SetAccent(themeName: string)
    local selected = Themes[themeName]
    if not selected then
        return
    end
    UI.CurrentThemeName = themeName
    currentTheme = selected
    currentColorSequence = buildColorSequence(selected)
    for _, cb in ipairs(accentCallbacks) do
        pcall(cb, currentTheme, currentColorSequence)
    end
    saveSettings()
end

local function safeCallback(fn, ...)
    if type(fn) ~= "function" then
        return
    end
    local ok, err = pcall(fn, ...)
    if not ok then
        warn("[INKOS Error]: " .. tostring(err))
    end
end

-- ------------------------------------------------------------------------------
-- Main Window Shell
-- ------------------------------------------------------------------------------
local container = Instance.new("Frame")
container.Name = "MainContainer"
container.AnchorPoint = Vector2.new(0.5, 0.5)
container.Size = UDim2.fromOffset(currentWinSize.X, currentWinSize.Y)
container.BackgroundColor3 = PALETTE.WindowBg
container.BackgroundTransparency = UI.TintAlpha
container.BorderSizePixel = 0
container.Visible = false
container.ZIndex = 10
container.Parent = screenGui
mainMaid:GiveTask(container)

local containerCorner = Instance.new("UICorner")
containerCorner.CornerRadius = UDim.new(0, 10)
containerCorner.Parent = container

local containerStroke = Instance.new("UIStroke")
containerStroke.Thickness = 1.2
containerStroke.Color = PALETTE.Border
containerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
containerStroke.Parent = container

local containerStrokeGrad = Instance.new("UIGradient")
containerStrokeGrad.Rotation = 135
containerStrokeGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, currentTheme.C1),
    ColorSequenceKeypoint.new(0.35, PALETTE.BorderBright),
    ColorSequenceKeypoint.new(1, PALETTE.Border),
})
containerStrokeGrad.Parent = containerStroke
RegisterAccent(function(theme)
    containerStrokeGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, theme.C1),
        ColorSequenceKeypoint.new(0.35, PALETTE.BorderBright),
        ColorSequenceKeypoint.new(1, PALETTE.Border),
    })
end)

local uiScaleObj = Instance.new("UIScale")
uiScaleObj.Scale = 1
uiScaleObj.Parent = container

local function computeEffectiveScale(): number
    local vp = getViewportSize()
    local screenCap = math.min(1.75, (vp.X * 0.96) / currentWinSize.X, (vp.Y * 0.94) / currentWinSize.Y)
    return math.clamp(userScaleMultiplier, 0.45, math.max(0.50, screenCap))
end

local isMinimized = false
local lastOpenHeight = currentWinSize.Y
local scaleBadgeLbl: TextButton? = nil
local settingsScaleSlider: any = nil

local function placeContainer(offsetVec: Vector2)
    local vp = getViewportSize()
    local effScale = uiScaleObj.Scale
    local halfW = (currentWinSize.X * effScale) * 0.5
    local halfH = ((isMinimized and 46 or currentWinSize.Y) * effScale) * 0.5
    local maxOffsetX = math.max(0, vp.X * 0.5 - halfW - 10)
    local maxOffsetY = math.max(0, vp.Y * 0.5 - halfH - 10)
    containerPos = Vector2.new(
        math.clamp(offsetVec.X, -maxOffsetX, maxOffsetX),
        math.clamp(offsetVec.Y, -maxOffsetY, maxOffsetY)
    )
    container.Position = UDim2.new(0.5, containerPos.X, 0.5, containerPos.Y)
end

local function updateViewportScaling()
    local eff = computeEffectiveScale()
    uiScaleObj.Scale = eff
    placeContainer(containerPos)
    if scaleBadgeLbl and scaleBadgeLbl.Parent then
        scaleBadgeLbl.Text = string.format("%d%%", math.floor(userScaleMultiplier * 100 + 0.5))
    end
end

function UI:SetScale(multiplier: number)
    userScaleMultiplier = math.clamp(tonumber(multiplier) or 1.0, 0.50, 1.75)
    updateViewportScaling()
    if settingsScaleSlider and type(settingsScaleSlider.Set) == "function" then
        settingsScaleSlider:Set(math.floor(userScaleMultiplier * 100 + 0.5), true)
    end
    saveSettings()
end

function UI:GetScale(): number
    return userScaleMultiplier
end

-- Popup Layer (Dropdown lists, Color Picker popups - never clipped by ScrollFrames!)
local popupOverlay = Instance.new("TextButton")
popupOverlay.Name = "PopupDismiss"
popupOverlay.Size = UDim2.new(1, 0, 1, 0)
popupOverlay.BackgroundTransparency = 1
popupOverlay.Text = ""
popupOverlay.Visible = false
popupOverlay.ZIndex = 120
popupOverlay.Parent = container

local activePopupFrame: GuiObject? = nil
local function closeActivePopup()
    if activePopupFrame and activePopupFrame.Parent then
        activePopupFrame.Visible = false
    end
    activePopupFrame = nil
    popupOverlay.Visible = false
end

mainMaid:GiveTask(popupOverlay.MouseButton1Click:Connect(closeActivePopup))

-- ------------------------------------------------------------------------------
-- Header Bar (46px) + INKOS Squid Brand Mark
-- ------------------------------------------------------------------------------
local headerBar = Instance.new("Frame")
headerBar.Name = "Header"
headerBar.Size = UDim2.new(1, 0, 0, 46)
headerBar.BackgroundColor3 = PALETTE.HeaderBg
headerBar.BackgroundTransparency = 0
headerBar.BorderSizePixel = 0
headerBar.ZIndex = 12
headerBar.Parent = container

local headerCorner = Instance.new("UICorner")
headerCorner.CornerRadius = UDim.new(0, 10)
headerCorner.Parent = headerBar

local headerSquareFill = Instance.new("Frame")
headerSquareFill.Name = "SquareBottom"
headerSquareFill.Size = UDim2.new(1, 0, 0, 10)
headerSquareFill.Position = UDim2.new(0, 0, 1, -10)
headerSquareFill.BackgroundColor3 = PALETTE.HeaderBg
headerSquareFill.BorderSizePixel = 0
headerSquareFill.ZIndex = 12
headerSquareFill.Parent = headerBar

local headerDivider = Instance.new("Frame")
headerDivider.Name = "Divider"
headerDivider.Size = UDim2.new(1, 0, 0, 1)
headerDivider.Position = UDim2.new(0, 0, 1, -1)
headerDivider.BackgroundColor3 = PALETTE.Border
headerDivider.BorderSizePixel = 0
headerDivider.ZIndex = 14
headerDivider.Parent = headerBar

-- INKOS Vector Logo Mark + Optional getcustomasset HD Upgrade
local function makeINKOSLogoMark(parent: Instance, size: UDim2, pos: UDim2): Frame
    local badge = Instance.new("Frame")
    badge.Name = "INKOSMark"
    badge.Size = size
    badge.Position = pos
    badge.AnchorPoint = Vector2.new(0, 0.5)
    badge.BackgroundTransparency = 1
    badge.BorderSizePixel = 0
    badge.ClipsDescendants = false
    badge.ZIndex = 15
    badge.Parent = parent

    local vecGroup = Instance.new("Frame")
    vecGroup.Name = "VectorSquid"
    vecGroup.Size = UDim2.new(1, 0, 1, 0)
    vecGroup.BackgroundTransparency = 1
    vecGroup.ZIndex = 16
    vecGroup.Parent = badge

    -- Squid upper crest flare (White INKREALM vector fallback)
    local tipCurl = Instance.new("Frame")
    tipCurl.Size = UDim2.fromOffset(7, 7)
    tipCurl.AnchorPoint = Vector2.new(0.5, 0.5)
    tipCurl.Position = UDim2.new(0.46, 0, 0.24, 0)
    tipCurl.Rotation = -22
    tipCurl.BackgroundColor3 = Color3.fromRGB(244, 244, 246)
    tipCurl.BorderSizePixel = 0
    tipCurl.ZIndex = 16
    tipCurl.Parent = vecGroup
    local tcCorner = Instance.new("UICorner")
    tcCorner.CornerRadius = UDim.new(0.4, 0)
    tcCorner.Parent = tipCurl

    local hoodDome = Instance.new("Frame")
    hoodDome.Size = UDim2.fromOffset(17, 14)
    hoodDome.AnchorPoint = Vector2.new(0.5, 0.5)
    hoodDome.Position = UDim2.new(0.5, 0, 0.44, 0)
    hoodDome.BackgroundColor3 = Color3.fromRGB(236, 238, 242)
    hoodDome.BorderSizePixel = 0
    hoodDome.ZIndex = 17
    hoodDome.Parent = vecGroup
    local hdCorner = Instance.new("UICorner")
    hdCorner.CornerRadius = UDim.new(1, 0)
    hdCorner.Parent = hoodDome

    -- Twin outward-curling tentacle wings
    local wingsList = {}
    for _, sideOffset in ipairs({ -8, 8 }) do
        local wing = Instance.new("Frame")
        wing.Size = UDim2.fromOffset(8, 9)
        wing.AnchorPoint = Vector2.new(0.5, 0.5)
        wing.Position = UDim2.new(0.5, sideOffset, 0.72, 0)
        wing.Rotation = sideOffset < 0 and -25 or 25
        wing.BackgroundColor3 = Color3.fromRGB(214, 216, 222)
        wing.BorderSizePixel = 0
        wing.ZIndex = 16
        wing.Parent = vecGroup
        local wCorner = Instance.new("UICorner")
        wCorner.CornerRadius = UDim.new(1, 0)
        wCorner.Parent = wing
        table.insert(wingsList, wing)
    end

    -- Dark hooded face cavity
    local faceMask = Instance.new("Frame")
    faceMask.Size = UDim2.fromOffset(13, 10)
    faceMask.AnchorPoint = Vector2.new(0.5, 0.5)
    faceMask.Position = UDim2.new(0.5, 0, 0.58, 0)
    faceMask.BackgroundColor3 = Color3.fromRGB(18, 18, 20)
    faceMask.BorderSizePixel = 0
    faceMask.ZIndex = 18
    faceMask.Parent = vecGroup
    local fmCorner = Instance.new("UICorner")
    fmCorner.CornerRadius = UDim.new(1, 0)
    fmCorner.Parent = faceMask

    -- Twin oval eyes accented with theme orange
    local eyeLeft = Instance.new("Frame")
    eyeLeft.Size = UDim2.fromOffset(3, 5)
    eyeLeft.AnchorPoint = Vector2.new(0.5, 0.5)
    eyeLeft.Position = UDim2.new(0.32, 0, 0.52, 0)
    eyeLeft.BackgroundColor3 = currentTheme.C1
    eyeLeft.BorderSizePixel = 0
    eyeLeft.ZIndex = 19
    eyeLeft.Parent = faceMask
    local elCorner = Instance.new("UICorner")
    elCorner.CornerRadius = UDim.new(1, 0)
    elCorner.Parent = eyeLeft

    local eyeRight = Instance.new("Frame")
    eyeRight.Size = UDim2.fromOffset(3, 5)
    eyeRight.AnchorPoint = Vector2.new(0.5, 0.5)
    eyeRight.Position = UDim2.new(0.68, 0, 0.52, 0)
    eyeRight.BackgroundColor3 = currentTheme.C1
    eyeRight.BorderSizePixel = 0
    eyeRight.ZIndex = 19
    eyeRight.Parent = faceMask
    local erCorner = Instance.new("UICorner")
    erCorner.CornerRadius = UDim.new(1, 0)
    erCorner.Parent = eyeRight

    RegisterAccent(function(theme)
        eyeLeft.BackgroundColor3 = theme.C1
        eyeRight.BackgroundColor3 = theme.C1
    end)

    -- Async HD transparent White PNG emblem upgrade
    local logoImg = Instance.new("ImageLabel")
    logoImg.Name = "INKOSPngLogo"
    logoImg.AnchorPoint = Vector2.new(0.5, 0.5)
    logoImg.Position = UDim2.new(0.5, 0, 0.5, 0)
    logoImg.Size = UDim2.new(1, 0, 1, 0)
    logoImg.BackgroundTransparency = 1
    logoImg.ScaleType = Enum.ScaleType.Fit
    pcall(function()
        logoImg.ResampleMode = Enum.ResamplerMode.Default
    end)
    logoImg.ImageColor3 = PALETTE.White
    logoImg.Image = ""
    logoImg.Visible = false
    logoImg.ZIndex = 20
    logoImg.Parent = badge

    requestINKOSLogoUri(function(assetUri)
        if logoImg.Parent then
            logoImg.Image = assetUri
            logoImg.Visible = true
            vecGroup.Visible = false
        end
    end)

    return badge
end

makeINKOSLogoMark(headerBar, UDim2.fromOffset(28, 28), UDim2.new(0, 12, 0.5, 0))

-- Right-aligned header controls (Search, FPS, Ping, Scale -, %, +, Minimize, Close)
local headerRight = Instance.new("Frame")
headerRight.Name = "HeaderRight"
headerRight.AnchorPoint = Vector2.new(1, 0.5)
headerRight.Position = UDim2.new(1, -10, 0.5, 0)
headerRight.Size = UDim2.fromOffset(412, 30)
headerRight.BackgroundTransparency = 1
headerRight.ZIndex = 15
headerRight.Parent = headerBar

local hrLayout = Instance.new("UIListLayout")
hrLayout.FillDirection = Enum.FillDirection.Horizontal
hrLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
hrLayout.VerticalAlignment = Enum.VerticalAlignment.Center
hrLayout.SortOrder = Enum.SortOrder.LayoutOrder
hrLayout.Padding = UDim.new(0, 5)
hrLayout.Parent = headerRight

-- Title Label (auto truncated so it NEVER overlaps Search/FPS/Ping)
local titleLabel = Instance.new("TextLabel")
titleLabel.Name = "Title"
titleLabel.AnchorPoint = Vector2.new(0, 0.5)
titleLabel.Position = UDim2.new(0, 50, 0.5, 0)
titleLabel.Size = UDim2.new(1, -470, 0, 26)
titleLabel.BackgroundTransparency = 1
titleLabel.Text = CONFIG.Title
titleLabel.TextSize = 16
titleLabel.TextColor3 = PALETTE.TextPrimary
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
titleLabel.ZIndex = 15
titleLabel.Parent = headerBar
applySarabun(titleLabel, Enum.FontWeight.Bold)

local titleGrad = Instance.new("UIGradient")
titleGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, currentTheme.C1),
    ColorSequenceKeypoint.new(0.28, PALETTE.White),
    ColorSequenceKeypoint.new(1, PALETTE.TextSecondary),
})
titleGrad.Parent = titleLabel
RegisterAccent(function(theme)
    titleGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, theme.C1),
        ColorSequenceKeypoint.new(0.28, PALETTE.White),
        ColorSequenceKeypoint.new(1, PALETTE.TextSecondary),
    })
end)

-- Search Box inside Header
local searchWrap = Instance.new("Frame")
searchWrap.Name = "SearchWrap"
searchWrap.LayoutOrder = 1
searchWrap.Size = UDim2.fromOffset(IS_TOUCH and 94 or 126, 26)
searchWrap.BackgroundColor3 = PALETTE.InputBg
searchWrap.BorderSizePixel = 0
searchWrap.ZIndex = 16
searchWrap.Parent = headerRight

local searchCorner = Instance.new("UICorner")
searchCorner.CornerRadius = UDim.new(0, 6)
searchCorner.Parent = searchWrap

local searchStroke = Instance.new("UIStroke")
searchStroke.Thickness = 1
searchStroke.Color = PALETTE.Border
searchStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
searchStroke.Parent = searchWrap

local searchBox = Instance.new("TextBox")
searchBox.Name = "SearchInput"
searchBox.Size = UDim2.new(1, -14, 1, 0)
searchBox.Position = UDim2.fromOffset(7, 0)
searchBox.BackgroundTransparency = 1
searchBox.PlaceholderText = "Search..."
searchBox.PlaceholderColor3 = PALETTE.TextMuted
searchBox.Text = ""
searchBox.TextColor3 = PALETTE.TextPrimary
searchBox.TextSize = 12
searchBox.TextXAlignment = Enum.TextXAlignment.Left
searchBox.ClearTextOnFocus = false
searchBox.ZIndex = 17
searchBox.Parent = searchWrap
applySarabun(searchBox, Enum.FontWeight.Regular)

mainMaid:GiveTask(searchBox.Focused:Connect(function()
    searchStroke.Color = currentTheme.C1
end))
mainMaid:GiveTask(searchBox.FocusLost:Connect(function()
    searchStroke.Color = PALETTE.Border
end))

local function makeMetricChip(name: string, text: string, order: number, width: number): TextLabel
    local chip = Instance.new("TextLabel")
    chip.Name = name
    chip.LayoutOrder = order
    chip.Size = UDim2.fromOffset(width, 24)
    chip.BackgroundColor3 = PALETTE.ControlBg
    chip.Text = text
    chip.TextSize = 11
    chip.TextColor3 = PALETTE.TextSecondary
    chip.ZIndex = 16
    chip.Parent = headerRight
    applySarabun(chip, Enum.FontWeight.SemiBold)

    local cCorner = Instance.new("UICorner")
    cCorner.CornerRadius = UDim.new(0, 6)
    cCorner.Parent = chip

    local cStroke = Instance.new("UIStroke")
    cStroke.Thickness = 1
    cStroke.Color = PALETTE.Border
    cStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    cStroke.Parent = chip

    return chip
end

local fpsChip = makeMetricChip("FpsChip", "60 FPS", 2, 52)
local pingChip = makeMetricChip("PingChip", "0 ms", 3, 48)

local function makeHeaderBtn(text: string, order: number, width: number?): TextButton
    local btn = Instance.new("TextButton")
    btn.LayoutOrder = order
    btn.Size = UDim2.fromOffset(width or 24, 24)
    btn.BackgroundColor3 = PALETTE.ControlBg
    btn.Text = text
    btn.TextSize = 12
    btn.TextColor3 = PALETTE.TextSecondary
    btn.AutoButtonColor = false
    btn.ZIndex = 16
    btn.Parent = headerRight
    applySarabun(btn, Enum.FontWeight.Bold)

    local bCorner = Instance.new("UICorner")
    bCorner.CornerRadius = UDim.new(0, 6)
    bCorner.Parent = btn

    local bStroke = Instance.new("UIStroke")
    bStroke.Thickness = 1
    bStroke.Color = PALETTE.Border
    bStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    bStroke.Parent = btn

    mainMaid:GiveTask(btn.MouseEnter:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = Color3.fromRGB(48, 48, 56), TextColor3 = PALETTE.TextPrimary }):Play()
        bStroke.Color = currentTheme.C1
    end))
    mainMaid:GiveTask(btn.MouseLeave:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = PALETTE.ControlBg, TextColor3 = PALETTE.TextSecondary }):Play()
        bStroke.Color = PALETTE.Border
    end))

    return btn
end

local scaleDownBtn = makeHeaderBtn("-", 4, 22)
local scaleResetBtn = makeHeaderBtn(string.format("%d%%", math.floor(userScaleMultiplier * 100 + 0.5)), 5, 38)
scaleBadgeLbl = scaleResetBtn
local scaleUpBtn = makeHeaderBtn("+", 6, 22)
local minBtn = makeHeaderBtn("_", 7, 24)
local closeBtn = makeHeaderBtn("X", 8, 24)

mainMaid:GiveTask(scaleDownBtn.MouseButton1Click:Connect(function()
    UI:SetScale(userScaleMultiplier - 0.10)
    UI:SetStatus(string.format("UI Scale: %d%%", math.floor(userScaleMultiplier * 100 + 0.5)))
end))
mainMaid:GiveTask(scaleResetBtn.MouseButton1Click:Connect(function()
    local rec = computeRecommendedScale(getViewportSize())
    UI:SetScale(rec)
    UI:SetStatus(string.format("UI Scale auto-fit: %d%%", math.floor(rec * 100 + 0.5)))
end))
mainMaid:GiveTask(scaleUpBtn.MouseButton1Click:Connect(function()
    UI:SetScale(userScaleMultiplier + 0.10)
    UI:SetStatus(string.format("UI Scale: %d%%", math.floor(userScaleMultiplier * 100 + 0.5)))
end))

-- ------------------------------------------------------------------------------
-- Header Dragging (Mouse & Touch)
-- ------------------------------------------------------------------------------
do
    local dragging = false
    local dragStartPos = Vector2.new(0, 0)
    local startContainerPos = Vector2.new(0, 0)

    mainMaid:GiveTask(headerBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStartPos = Vector2.new(input.Position.X, input.Position.Y)
            startContainerPos = containerPos
        end
    end))

    mainMaid:GiveTask(UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = (Vector2.new(input.Position.X, input.Position.Y) - dragStartPos) / math.max(0.1, uiScaleObj.Scale)
            placeContainer(startContainerPos + delta)
        end
    end))

    mainMaid:GiveTask(UserInputService.InputEnded:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            saveSettings()
        end
    end))
end

-- ------------------------------------------------------------------------------
-- Top Horizontal Tab Strip (36px - ZERO Overflow/Clipping!)
-- ------------------------------------------------------------------------------
local bodyRoot = Instance.new("Frame")
bodyRoot.Name = "BodyRoot"
bodyRoot.Size = UDim2.new(1, 0, 1, -46)
bodyRoot.Position = UDim2.fromOffset(0, 46)
bodyRoot.BackgroundTransparency = 1
bodyRoot.ClipsDescendants = true
bodyRoot.ZIndex = 11
bodyRoot.Parent = container

local tabStripWrap = Instance.new("Frame")
tabStripWrap.Name = "TabStrip"
tabStripWrap.Size = UDim2.new(1, 0, 0, 36)
tabStripWrap.Position = UDim2.fromOffset(0, 0)
tabStripWrap.BackgroundColor3 = PALETTE.HeaderBg
tabStripWrap.BorderSizePixel = 0
tabStripWrap.ZIndex = 12
tabStripWrap.Parent = bodyRoot

local tabStripBottom = Instance.new("Frame")
tabStripBottom.Name = "Divider"
tabStripBottom.Size = UDim2.new(1, 0, 0, 1)
tabStripBottom.Position = UDim2.new(0, 0, 1, -1)
tabStripBottom.BackgroundColor3 = PALETTE.Border
tabStripBottom.BorderSizePixel = 0
tabStripBottom.ZIndex = 13
tabStripBottom.Parent = tabStripWrap

local tabScroll = Instance.new("ScrollingFrame")
tabScroll.Name = "TabScroll"
tabScroll.Size = UDim2.new(1, -20, 1, -1)
tabScroll.Position = UDim2.fromOffset(10, 0)
tabScroll.BackgroundTransparency = 1
tabScroll.BorderSizePixel = 0
tabScroll.CanvasSize = UDim2.fromOffset(0, 0)
tabScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
tabScroll.ScrollingDirection = Enum.ScrollingDirection.X
tabScroll.ScrollBarThickness = 2
tabScroll.ScrollBarImageColor3 = currentTheme.C1
tabScroll.ScrollBarImageTransparency = 0.45
tabScroll.ZIndex = 13
tabScroll.Parent = tabStripWrap

RegisterAccent(function(theme)
    tabScroll.ScrollBarImageColor3 = theme.C1
end)

local tabListLayout = Instance.new("UIListLayout")
tabListLayout.FillDirection = Enum.FillDirection.Horizontal
tabListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
tabListLayout.VerticalAlignment = Enum.VerticalAlignment.Center
tabListLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabListLayout.Padding = UDim.new(0, 6)
tabListLayout.Parent = tabScroll

-- Page Container (Between TabStrip 36px and Footer 28px)
local pagesHost = Instance.new("Frame")
pagesHost.Name = "PagesHost"
pagesHost.Size = UDim2.new(1, -16, 1, -72)
pagesHost.Position = UDim2.fromOffset(8, 40)
pagesHost.BackgroundTransparency = 1
pagesHost.ClipsDescendants = true
pagesHost.ZIndex = 11
pagesHost.Parent = bodyRoot

-- ------------------------------------------------------------------------------
-- Bottom Status & User Footer (28px)
-- ------------------------------------------------------------------------------
local footerBar = Instance.new("Frame")
footerBar.Name = "Footer"
footerBar.Size = UDim2.new(1, 0, 0, 28)
footerBar.Position = UDim2.new(0, 0, 1, -28)
footerBar.BackgroundColor3 = PALETTE.HeaderBg
footerBar.BorderSizePixel = 0
footerBar.ZIndex = 12
footerBar.Parent = bodyRoot

local footerCorner = Instance.new("UICorner")
footerCorner.CornerRadius = UDim.new(0, 10)
footerCorner.Parent = footerBar

local footerTopFill = Instance.new("Frame")
footerTopFill.Size = UDim2.new(1, 0, 0, 10)
footerTopFill.BackgroundColor3 = PALETTE.HeaderBg
footerTopFill.BorderSizePixel = 0
footerTopFill.ZIndex = 12
footerTopFill.Parent = footerBar

local footerLine = Instance.new("Frame")
footerLine.Size = UDim2.new(1, 0, 0, 1)
footerLine.BackgroundColor3 = PALETTE.Border
footerLine.BorderSizePixel = 0
footerLine.ZIndex = 13
footerLine.Parent = footerBar

local stateDot = Instance.new("Frame")
stateDot.Name = "StateDot"
stateDot.AnchorPoint = Vector2.new(0, 0.5)
stateDot.Position = UDim2.new(0, 12, 0.5, 0)
stateDot.Size = UDim2.fromOffset(7, 7)
stateDot.BackgroundColor3 = PALETTE.Green
stateDot.BorderSizePixel = 0
stateDot.ZIndex = 14
stateDot.Parent = footerBar
local sdCorner = Instance.new("UICorner")
sdCorner.CornerRadius = UDim.new(1, 0)
sdCorner.Parent = stateDot

local footerRightInfo = Instance.new("TextLabel")
footerRightInfo.Name = "UserSession"
footerRightInfo.AnchorPoint = Vector2.new(1, 0.5)
footerRightInfo.Position = UDim2.new(1, -26, 0.5, 0)
footerRightInfo.Size = UDim2.fromOffset(240, 20)
footerRightInfo.BackgroundTransparency = 1
footerRightInfo.Text = string.format("%s | 0 ACTIVE | 00:00:00", localPlayer and localPlayer.Name or "INKOS")
footerRightInfo.TextSize = 11
footerRightInfo.TextColor3 = PALETTE.TextMuted
footerRightInfo.TextXAlignment = Enum.TextXAlignment.Right
footerRightInfo.ZIndex = 14
footerRightInfo.Parent = footerBar
applySarabun(footerRightInfo, Enum.FontWeight.Medium)

local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "StatusText"
statusLabel.AnchorPoint = Vector2.new(0, 0.5)
statusLabel.Position = UDim2.new(0, 25, 0.5, 0)
statusLabel.Size = UDim2.new(1, -280, 0, 20)
statusLabel.BackgroundTransparency = 1
statusLabel.Text = "Ready"
statusLabel.TextSize = 12
statusLabel.TextColor3 = PALETTE.TextSecondary
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.TextTruncate = Enum.TextTruncate.AtEnd
statusLabel.ZIndex = 14
statusLabel.Parent = footerBar
applySarabun(statusLabel, Enum.FontWeight.Regular)

-- Resize Handle (Bottom-Right Corner)
local resizeHandle = Instance.new("TextButton")
resizeHandle.Name = "ResizeGrip"
resizeHandle.AnchorPoint = Vector2.new(1, 1)
resizeHandle.Position = UDim2.new(1, -4, 1, -3)
resizeHandle.Size = UDim2.fromOffset(18, 18)
resizeHandle.BackgroundTransparency = 1
resizeHandle.Text = "//"
resizeHandle.TextSize = 11
resizeHandle.TextColor3 = PALETTE.TextMuted
resizeHandle.ZIndex = 20
resizeHandle.Parent = footerBar
applySarabun(resizeHandle, Enum.FontWeight.Bold)

do
    local resizing = false
    local rStart = Vector2.new(0, 0)
    local rStartSize = currentWinSize

    mainMaid:GiveTask(resizeHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if isMinimized then
                return
            end
            resizing = true
            rStart = Vector2.new(input.Position.X, input.Position.Y)
            rStartSize = currentWinSize
        end
    end))

    mainMaid:GiveTask(UserInputService.InputChanged:Connect(function(input)
        if resizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local vp = getViewportSize()
            local sc = math.max(0.1, uiScaleObj.Scale)
            local delta = (Vector2.new(input.Position.X, input.Position.Y) - rStart) / sc
            currentWinSize = Vector2.new(
                math.clamp(rStartSize.X + delta.X, MIN_WIDTH, math.floor(vp.X * 0.96)),
                math.clamp(rStartSize.Y + delta.Y, MIN_HEIGHT, math.floor(vp.Y * 0.92))
            )
            lastOpenHeight = currentWinSize.Y
            container.Size = UDim2.fromOffset(currentWinSize.X, currentWinSize.Y)
            placeContainer(containerPos)
        end
    end))

    mainMaid:GiveTask(UserInputService.InputEnded:Connect(function(input)
        if resizing and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            resizing = false
            saveSettings()
        end
    end))
end

local activeToggleCount = 0
local function updateFooterSummary(elapsedSec: number?)
    local secs = elapsedSec or 0
    local h = math.floor(secs / 3600)
    local m = math.floor((secs % 3600) / 60)
    local s = math.floor(secs % 60)
    footerRightInfo.Text = string.format(
        "%s  |  %d ACTIVE  |  %02d:%02d:%02d",
        localPlayer and localPlayer.Name or "INKOS",
        activeToggleCount,
        h,
        m,
        s
    )
end

local function incrementActiveCount(delta: number)
    activeToggleCount = math.max(0, activeToggleCount + delta)
    updateFooterSummary(nil)
end

function UI:SetStatus(message: string)
    statusLabel.Text = tostring(message or "")
end

function UI:SetState(stateName: string)
    local color = PALETTE.Green
    if stateName == "Working" or stateName == "Farming" then
        color = currentTheme.C1
    elseif stateName == "Error" or stateName == "Stopped" then
        color = PALETTE.Red
    elseif stateName == "Idle" then
        color = PALETTE.TextMuted
    end
    stateDot.BackgroundColor3 = color
end

function UI:Minimize(state: boolean?)
    local target = (state ~= nil) and (state == true) or not isMinimized
    if target == isMinimized then
        return
    end
    isMinimized = target
    closeActivePopup()
    if isMinimized then
        lastOpenHeight = currentWinSize.Y
        bodyRoot.Visible = false
        headerDivider.Visible = false
        TweenService:Create(container, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Size = UDim2.fromOffset(currentWinSize.X, 46),
        }):Play()
        minBtn.Text = "^"
    else
        TweenService:Create(container, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Size = UDim2.fromOffset(currentWinSize.X, lastOpenHeight),
        }):Play()
        bodyRoot.Visible = true
        headerDivider.Visible = true
        minBtn.Text = "_"
    end
end

function UI:IsMinimized(): boolean
    return isMinimized
end

mainMaid:GiveTask(minBtn.MouseButton1Click:Connect(function()
    UI:Minimize()
end))
mainMaid:GiveTask(closeBtn.MouseButton1Click:Connect(function()
    UI:Toggle(false)
end))

-- ------------------------------------------------------------------------------
-- Floating Sticky INK Button (Orange + Grey + White + Obsidian Black)
-- ------------------------------------------------------------------------------
local ORB_SIZE = 58
local orb = Instance.new("Frame")
orb.Name = "PrismOrb"
orb.Size = UDim2.fromOffset(ORB_SIZE, ORB_SIZE)
orb.AnchorPoint = Vector2.new(0.5, 0.5)
orb.BackgroundColor3 = Color3.fromRGB(15, 15, 17)
orb.BackgroundTransparency = 0.06
orb.Active = true
orb.ZIndex = 40
orb.Parent = screenGui
mainMaid:GiveTask(orb)

local function placeOrb(wanted: Vector2)
    local vp = getViewportSize()
    orbPos = Vector2.new(math.clamp(wanted.X, 34, vp.X - 34), math.clamp(wanted.Y, 34, vp.Y - 34))
    orb.Position = UDim2.fromOffset(orbPos.X, orbPos.Y)
end
placeOrb(orbPos)

local orbCorner = Instance.new("UICorner")
orbCorner.CornerRadius = UDim.new(1, 0)
orbCorner.Parent = orb

local orbScale = Instance.new("UIScale")
orbScale.Parent = orb

local orbGrad = Instance.new("UIGradient")
orbGrad.Rotation = 135
orbGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(36, 36, 40)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(14, 14, 16)),
})
orbGrad.Parent = orb

local orbRings = {}
for idx = 1, 2 do
    local ring = Instance.new("Frame")
    ring.Name = "Ring" .. idx
    ring.AnchorPoint = Vector2.new(0.5, 0.5)
    ring.Position = UDim2.new(0.5, 0, 0.5, 0)
    ring.Size = UDim2.fromOffset(ORB_SIZE, ORB_SIZE)
    ring.BackgroundTransparency = 1
    ring.ZIndex = 39
    ring.Parent = orb

    local rCorner = Instance.new("UICorner")
    rCorner.CornerRadius = UDim.new(1, 0)
    rCorner.Parent = ring

    local rStroke = Instance.new("UIStroke")
    rStroke.Thickness = 1.4
    rStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    rStroke.Parent = ring

    orbRings[idx] = { Frame = ring, Stroke = rStroke, Phase = (idx - 1) / 2 }
end

local orbStroke = Instance.new("UIStroke")
orbStroke.Thickness = 2
orbStroke.Color = PALETTE.White
orbStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
orbStroke.Parent = orb

local orbStrokeGrad = Instance.new("UIGradient")
orbStrokeGrad.Color = currentColorSequence
orbStrokeGrad.Parent = orbStroke

local orbFace = Instance.new("TextLabel")
orbFace.Name = "InkLabel"
orbFace.Size = UDim2.new(1, 0, 1, 0)
orbFace.BackgroundTransparency = 1
orbFace.Text = "INK"
orbFace.TextSize = 18
orbFace.TextColor3 = PALETTE.White
orbFace.ZIndex = 42
orbFace.Parent = orb
applySarabun(orbFace, Enum.FontWeight.ExtraBold)

local orbFaceGrad = Instance.new("UIGradient")
orbFaceGrad.Parent = orbFace

local orbDot = Instance.new("Frame")
orbDot.Name = "OrangeDot"
orbDot.AnchorPoint = Vector2.new(0.5, 0.5)
orbDot.Position = UDim2.new(0.5, 0, 0.16, 0)
orbDot.Size = UDim2.fromOffset(6, 6)
orbDot.BackgroundColor3 = currentTheme.C1
orbDot.BorderSizePixel = 0
orbDot.ZIndex = 42
orbDot.Parent = orb
local odCorner = Instance.new("UICorner")
odCorner.CornerRadius = UDim.new(1, 0)
odCorner.Parent = orbDot

local orbLogo = Instance.new("ImageLabel")
orbLogo.Name = "OrbLogo"
orbLogo.AnchorPoint = Vector2.new(0.5, 0.5)
orbLogo.Position = UDim2.new(0.5, 0, 0.5, 0)
orbLogo.Size = UDim2.fromOffset(38, 38)
orbLogo.BackgroundTransparency = 1
orbLogo.ScaleType = Enum.ScaleType.Fit
pcall(function()
    orbLogo.ResampleMode = Enum.ResamplerMode.Default
end)
orbLogo.ImageColor3 = PALETTE.White
orbLogo.Image = ""
orbLogo.Visible = false
orbLogo.ZIndex = 43
orbLogo.Parent = orb

requestINKOSLogoUri(function(assetUri)
    if orbLogo.Parent then
        orbLogo.Image = assetUri
        orbLogo.Visible = true
        orbFace.Visible = false
        orbDot.Visible = false
    end
end)

RegisterAccent(function(theme, seq)
    orbRings[1].Stroke.Color = theme.C1
    orbRings[2].Stroke.Color = Color3.fromRGB(168, 170, 178)
    orbStrokeGrad.Color = seq
    orbDot.BackgroundColor3 = theme.C1
    orbFaceGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, PALETTE.White),
        ColorSequenceKeypoint.new(0.5, theme.C1),
        ColorSequenceKeypoint.new(1, theme.C3),
    })
end)

do
    local isDraggingOrb = false
    local isHoveringOrb = false
    local orbDragStart = Vector2.new(0, 0)
    local orbOrigin = Vector2.new(0, 0)
    local orbTravelDist = 0

    local function tweenOrbScale(val: number)
        TweenService:Create(orbScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = val }):Play()
    end

    mainMaid:GiveTask(orb.MouseEnter:Connect(function()
        isHoveringOrb = true
        if not isDraggingOrb then
            tweenOrbScale(1.10)
        end
    end))
    mainMaid:GiveTask(orb.MouseLeave:Connect(function()
        isHoveringOrb = false
        if not isDraggingOrb then
            tweenOrbScale(1.0)
        end
    end))
    mainMaid:GiveTask(orb.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            isDraggingOrb = true
            orbTravelDist = 0
            orbDragStart = Vector2.new(input.Position.X, input.Position.Y)
            orbOrigin = orbPos
            tweenOrbScale(0.92)
        end
    end))
    mainMaid:GiveTask(UserInputService.InputChanged:Connect(function(input)
        if isDraggingOrb and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local diff = Vector2.new(input.Position.X, input.Position.Y) - orbDragStart
            orbTravelDist = math.max(orbTravelDist, diff.Magnitude)
            if orbTravelDist > 6 then
                placeOrb(orbOrigin + diff)
            end
        end
    end))
    mainMaid:GiveTask(UserInputService.InputEnded:Connect(function(input)
        if isDraggingOrb and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            isDraggingOrb = false
            tweenOrbScale(isHoveringOrb and 1.10 or 1.0)
            if orbTravelDist <= 6 then
                UI:Toggle()
            else
                saveSettings()
            end
        end
    end))
end

-- ------------------------------------------------------------------------------
-- Notification Toast Stack
-- ------------------------------------------------------------------------------
local toastHolder = Instance.new("Frame")
toastHolder.Name = "Toasts"
toastHolder.AnchorPoint = Vector2.new(1, 1)
toastHolder.Position = UDim2.new(1, -16, 1, -16)
toastHolder.Size = UDim2.fromOffset(280, 220)
toastHolder.BackgroundTransparency = 1
toastHolder.ZIndex = 60
toastHolder.Parent = screenGui
mainMaid:GiveTask(toastHolder)

local toastLayout = Instance.new("UIListLayout")
toastLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
toastLayout.Padding = UDim.new(0, 6)
toastLayout.Parent = toastHolder

function UI:Notify(opts: { Title: string?, Text: string?, Content: string?, Duration: number? })
    opts = opts or {}
    local titleStr = tostring(opts.Title or "INKOS")
    local bodyStr = tostring(opts.Text or opts.Content or "")
    local duration = math.clamp(tonumber(opts.Duration) or 2.8, 1, 10)

    local card = Instance.new("Frame")
    card.Size = UDim2.new(1, 0, 0, 0)
    card.AutomaticSize = Enum.AutomaticSize.Y
    card.BackgroundColor3 = PALETTE.HeaderBg
    card.BackgroundTransparency = 0.06
    card.BorderSizePixel = 0
    card.ZIndex = 61
    card.Parent = toastHolder

    local cCorner = Instance.new("UICorner")
    cCorner.CornerRadius = UDim.new(0, 8)
    cCorner.Parent = card

    local cStroke = Instance.new("UIStroke")
    cStroke.Thickness = 1
    cStroke.Color = PALETTE.Border
    cStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    cStroke.Parent = card

    local bar = Instance.new("Frame")
    bar.Size = UDim2.fromOffset(3, 28)
    bar.Position = UDim2.fromOffset(7, 8)
    bar.BackgroundColor3 = currentTheme.C1
    bar.BorderSizePixel = 0
    bar.ZIndex = 62
    bar.Parent = card
    local barCorner = Instance.new("UICorner")
    barCorner.CornerRadius = UDim.new(1, 0)
    barCorner.Parent = bar

    local textBox = Instance.new("Frame")
    textBox.Name = "ToastText"
    textBox.Size = UDim2.new(1, 0, 0, 0)
    textBox.AutomaticSize = Enum.AutomaticSize.Y
    textBox.BackgroundTransparency = 1
    textBox.ZIndex = 62
    textBox.Parent = card

    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 16)
    pad.PaddingRight = UDim.new(0, 10)
    pad.PaddingTop = UDim.new(0, 7)
    pad.PaddingBottom = UDim.new(0, 7)
    pad.Parent = textBox

    local stack = Instance.new("UIListLayout")
    stack.SortOrder = Enum.SortOrder.LayoutOrder
    stack.Padding = UDim.new(0, 2)
    stack.Parent = textBox

    local tLbl = Instance.new("TextLabel")
    tLbl.LayoutOrder = 1
    tLbl.Size = UDim2.new(1, 0, 0, 16)
    tLbl.BackgroundTransparency = 1
    tLbl.Text = titleStr
    tLbl.TextSize = 12
    tLbl.TextColor3 = PALETTE.TextPrimary
    tLbl.TextXAlignment = Enum.TextXAlignment.Left
    tLbl.TextTruncate = Enum.TextTruncate.AtEnd
    tLbl.ZIndex = 62
    tLbl.Parent = textBox
    applySarabun(tLbl, Enum.FontWeight.Bold)

    local bLbl = Instance.new("TextLabel")
    bLbl.LayoutOrder = 2
    bLbl.Size = UDim2.new(1, 0, 0, 0)
    bLbl.AutomaticSize = Enum.AutomaticSize.Y
    bLbl.BackgroundTransparency = 1
    bLbl.TextWrapped = true
    bLbl.Text = bodyStr
    bLbl.TextSize = 11
    bLbl.TextColor3 = PALETTE.TextSecondary
    bLbl.TextXAlignment = Enum.TextXAlignment.Left
    bLbl.ZIndex = 62
    bLbl.Parent = textBox
    applySarabun(bLbl, Enum.FontWeight.Regular)

    task.delay(duration, function()
        if not card.Parent then
            return
        end
        TweenService:Create(card, TweenInfo.new(0.20), { BackgroundTransparency = 1 }):Play()
        TweenService:Create(tLbl, TweenInfo.new(0.20), { TextTransparency = 1 }):Play()
        TweenService:Create(bLbl, TweenInfo.new(0.20), { TextTransparency = 1 }):Play()
        task.wait(0.22)
        if card.Parent then
            card:Destroy()
        end
    end)
end

-- ------------------------------------------------------------------------------
-- Tab & Section System (Balanced Dual-Column, Search Filter, Config Registry)
-- ------------------------------------------------------------------------------
local tabsList = {}
local activeTabObj = nil
local allSearchables = {}
local allSectionCards = {}
local tabOrderCounter = 0

local function formatBindShort(bind: any): string
    if bind == nil or bind == "None" then
        return "None"
    end
    if typeof(bind) == "EnumItem" then
        if bind == Enum.UserInputType.MouseButton2 then
            return "MB2"
        elseif bind == Enum.UserInputType.MouseButton1 then
            return "MB1"
        elseif bind == Enum.UserInputType.MouseButton3 then
            return "MB3"
        end
        return bind.Name
    end
    return tostring(bind)
end

local function parseBindString(v: any): any
    if type(v) ~= "string" or v == "" or v == "None" then
        return nil
    elseif v == "MB2" then
        return Enum.UserInputType.MouseButton2
    elseif v == "MB1" then
        return Enum.UserInputType.MouseButton1
    elseif v == "MB3" then
        return Enum.UserInputType.MouseButton3
    end
    local ok, kc = pcall(function()
        return Enum.KeyCode:FromName(v)
    end)
    return (ok and kc) or nil
end

local function applySearchFilter(queryRaw: string)
    local q = string.lower(string.gsub(queryRaw or "", "^%s*(.-)%s*$", "%1"))
    local cardHasMatch: { [Instance]: boolean } = {}
    for _, item in ipairs(allSearchables) do
        if item.Frame and item.Frame.Parent then
            local show = (q == "") or (string.find(item.SearchText, q, 1, true) ~= nil)
            item.Frame.Visible = show
            if show and item.Card then
                cardHasMatch[item.Card] = true
            end
        end
    end
    for _, secCard in ipairs(allSectionCards) do
        if secCard and secCard.Parent then
            secCard.Visible = (q == "") or (cardHasMatch[secCard] == true)
        end
    end
end

mainMaid:GiveTask(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    applySearchFilter(searchBox.Text)
end))

local function makeConfigKey(flagHint: string?, fallbackKey: string): string
    local key = tostring(flagHint or fallbackKey)
    if UI._configRegistry[key] then
        local idx = 2
        while UI._configRegistry[key .. "_" .. idx] do
            idx += 1
        end
        key = key .. "_" .. idx
    end
    return key
end

local function registerConfigEntry(key: string, getFn: () -> any, setFn: (any) -> (), kind: string, ignoreSave: boolean?)
    if ignoreSave then
        return
    end
    UI._configRegistry[key] = {
        Key = key,
        Kind = kind,
        Get = getFn,
        Set = setFn,
    }
    table.insert(UI._configOrder, key)
end

local function selectTab(tabObj)
    if activeTabObj == tabObj then
        return
    end
    closeActivePopup()
    if activeTabObj then
        activeTabObj.Page.Visible = false
        activeTabObj.Indicator.Visible = false
        TweenService:Create(activeTabObj.Button, TweenInfo.new(0.15), {
            BackgroundColor3 = PALETTE.HeaderBg,
            TextColor3 = PALETTE.TextMuted,
        }):Play()
    end
    activeTabObj = tabObj
    tabObj.Page.Visible = true
    tabObj.Indicator.Visible = true
    TweenService:Create(tabObj.Button, TweenInfo.new(0.15), {
        BackgroundColor3 = PALETTE.CardBg,
        TextColor3 = PALETTE.TextPrimary,
    }):Play()
end

function UI:Tab(tabTitle: string)
    local cleanTitle = tostring(tabTitle or "Tab")
    tabOrderCounter += 1

    local tabBtn = Instance.new("TextButton")
    tabBtn.Name = "TabBtn_" .. cleanTitle
    tabBtn.LayoutOrder = tabOrderCounter
    tabBtn.AutomaticSize = Enum.AutomaticSize.X
    tabBtn.Size = UDim2.fromOffset(64, 28)
    tabBtn.BackgroundColor3 = PALETTE.HeaderBg
    tabBtn.Text = cleanTitle
    tabBtn.TextSize = 13
    tabBtn.TextColor3 = PALETTE.TextMuted
    tabBtn.AutoButtonColor = false
    tabBtn.ZIndex = 14
    tabBtn.Parent = tabScroll
    applySarabun(tabBtn, Enum.FontWeight.SemiBold)

    local tbPad = Instance.new("UIPadding")
    tbPad.PaddingLeft = UDim.new(0, 14)
    tbPad.PaddingRight = UDim.new(0, 14)
    tbPad.Parent = tabBtn

    local tbCorner = Instance.new("UICorner")
    tbCorner.CornerRadius = UDim.new(0, 6)
    tbCorner.Parent = tabBtn

    local indicator = Instance.new("Frame")
    indicator.Name = "ActiveBar"
    indicator.AnchorPoint = Vector2.new(0.5, 1)
    indicator.Position = UDim2.new(0.5, 0, 1, 1)
    indicator.Size = UDim2.new(0.72, 0, 0, 2)
    indicator.BackgroundColor3 = currentTheme.C1
    indicator.BorderSizePixel = 0
    indicator.Visible = false
    indicator.ZIndex = 15
    indicator.Parent = tabBtn

    RegisterAccent(function(theme)
        indicator.BackgroundColor3 = theme.C1
    end)

    local page = Instance.new("ScrollingFrame")
    page.Name = "Page_" .. cleanTitle
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.CanvasSize = UDim2.fromOffset(0, 0)
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.ScrollingDirection = Enum.ScrollingDirection.Y
    page.ScrollBarThickness = 4
    page.ScrollBarImageColor3 = currentTheme.C1
    page.ScrollBarImageTransparency = 0.35
    page.Visible = false
    page.ZIndex = 11
    page.Parent = pagesHost

    RegisterAccent(function(theme)
        page.ScrollBarImageColor3 = theme.C1
    end)

    local pagePad = Instance.new("UIPadding")
    pagePad.PaddingTop = UDim.new(0, 4)
    pagePad.PaddingBottom = UDim.new(0, 8)
    pagePad.PaddingLeft = UDim.new(0, 2)
    pagePad.PaddingRight = UDim.new(0, 6)
    pagePad.Parent = page

    local columnsRow = Instance.new("Frame")
    columnsRow.Name = "Columns"
    columnsRow.Size = UDim2.new(1, 0, 0, 0)
    columnsRow.AutomaticSize = Enum.AutomaticSize.Y
    columnsRow.BackgroundTransparency = 1
    columnsRow.ZIndex = 11
    columnsRow.Parent = page

    local leftCol = Instance.new("Frame")
    leftCol.Name = "LeftCol"
    leftCol.Size = UDim2.new(1, 0, 0, 0) -- Full width when only 1 column is used
    leftCol.Position = UDim2.fromOffset(0, 0)
    leftCol.AutomaticSize = Enum.AutomaticSize.Y
    leftCol.BackgroundTransparency = 1
    leftCol.ZIndex = 11
    leftCol.Parent = columnsRow

    local leftLayout = Instance.new("UIListLayout")
    leftLayout.SortOrder = Enum.SortOrder.LayoutOrder
    leftLayout.Padding = UDim.new(0, 10)
    leftLayout.Parent = leftCol

    local rightCol = Instance.new("Frame")
    rightCol.Name = "RightCol"
    rightCol.Size = UDim2.new(0.5, -5, 0, 0)
    rightCol.Position = UDim2.new(0.5, 5, 0, 0)
    rightCol.AutomaticSize = Enum.AutomaticSize.Y
    rightCol.BackgroundTransparency = 1
    rightCol.Visible = false
    rightCol.ZIndex = 11
    rightCol.Parent = columnsRow

    local rightLayout = Instance.new("UIListLayout")
    rightLayout.SortOrder = Enum.SortOrder.LayoutOrder
    rightLayout.Padding = UDim.new(0, 10)
    rightLayout.Parent = rightCol

    local tabObj = {
        Title = cleanTitle,
        Button = tabBtn,
        Indicator = indicator,
        Page = page,
        LeftCount = 0,
        RightCount = 0,
        SecOrder = 0,
    }
    table.insert(tabsList, tabObj)

    mainMaid:GiveTask(tabBtn.MouseEnter:Connect(function()
        if activeTabObj ~= tabObj then
            TweenService:Create(tabBtn, TweenInfo.new(0.12), { TextColor3 = PALETTE.TextSecondary }):Play()
        end
    end))
    mainMaid:GiveTask(tabBtn.MouseLeave:Connect(function()
        if activeTabObj ~= tabObj then
            TweenService:Create(tabBtn, TweenInfo.new(0.12), { TextColor3 = PALETTE.TextMuted }):Play()
        end
    end))
    mainMaid:GiveTask(tabBtn.MouseButton1Click:Connect(function()
        selectTab(tabObj)
    end))

    if #tabsList == 1 then
        selectTab(tabObj)
    end

    local TabApi = {}

    function TabApi:Section(sectionTitle: string, sidePref: string?)
        local secTitle = tostring(sectionTitle or "Section")
        tabObj.SecOrder += 1

        local useRight = false
        if sidePref == "Right" then
            useRight = true
        elseif sidePref == "Left" then
            useRight = false
        else
            useRight = tabObj.RightCount < tabObj.LeftCount
        end

        local targetCol = leftCol
        if useRight then
            tabObj.RightCount += 1
            targetCol = rightCol
            leftCol.Size = UDim2.new(0.5, -5, 0, 0)
            rightCol.Visible = true
        else
            tabObj.LeftCount += 1
        end

        local card = Instance.new("Frame")
        card.Name = "Section_" .. secTitle
        card.LayoutOrder = tabObj.SecOrder
        card.Size = UDim2.new(1, 0, 0, 0)
        card.AutomaticSize = Enum.AutomaticSize.Y
        card.BackgroundColor3 = PALETTE.CardBg
        card.BorderSizePixel = 0
        card.ZIndex = 12
        card.Parent = targetCol

        local cardCorner = Instance.new("UICorner")
        cardCorner.CornerRadius = UDim.new(0, 8)
        cardCorner.Parent = card

        local cardStroke = Instance.new("UIStroke")
        cardStroke.Thickness = 1
        cardStroke.Color = PALETTE.Border
        cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        cardStroke.Parent = card

        local cardLayout = Instance.new("UIListLayout")
        cardLayout.SortOrder = Enum.SortOrder.LayoutOrder
        cardLayout.Padding = UDim.new(0, 6)
        cardLayout.Parent = card

        local cardPad = Instance.new("UIPadding")
        cardPad.PaddingTop = UDim.new(0, 8)
        cardPad.PaddingBottom = UDim.new(0, 10)
        cardPad.PaddingLeft = UDim.new(0, 10)
        cardPad.PaddingRight = UDim.new(0, 10)
        cardPad.Parent = card

        -- Section Header Row (Orange accent bar + Bold Sarabun title)
        local secHeader = Instance.new("Frame")
        secHeader.Name = "SecHeader"
        secHeader.LayoutOrder = 0
        secHeader.Size = UDim2.new(1, 0, 0, 22)
        secHeader.BackgroundTransparency = 1
        secHeader.ZIndex = 13
        secHeader.Parent = card

        local accentBar = Instance.new("Frame")
        accentBar.Size = UDim2.fromOffset(3, 14)
        accentBar.AnchorPoint = Vector2.new(0, 0.5)
        accentBar.Position = UDim2.new(0, 0, 0.5, 0)
        accentBar.BackgroundColor3 = currentTheme.C1
        accentBar.BorderSizePixel = 0
        accentBar.ZIndex = 14
        accentBar.Parent = secHeader
        local abCorner = Instance.new("UICorner")
        abCorner.CornerRadius = UDim.new(1, 0)
        abCorner.Parent = accentBar

        RegisterAccent(function(theme)
            accentBar.BackgroundColor3 = theme.C1
        end)

        local secLbl = Instance.new("TextLabel")
        secLbl.Size = UDim2.new(1, -10, 1, 0)
        secLbl.Position = UDim2.fromOffset(9, 0)
        secLbl.BackgroundTransparency = 1
        secLbl.Text = secTitle
        secLbl.TextSize = 13
        secLbl.TextColor3 = PALETTE.TextPrimary
        secLbl.TextXAlignment = Enum.TextXAlignment.Left
        secLbl.TextTruncate = Enum.TextTruncate.AtEnd
        secLbl.ZIndex = 14
        secLbl.Parent = secHeader
        applySarabun(secLbl, Enum.FontWeight.Bold)

        local secDivider = Instance.new("Frame")
        secDivider.LayoutOrder = 1
        secDivider.Size = UDim2.new(1, 0, 0, 1)
        secDivider.BackgroundColor3 = PALETTE.Border
        secDivider.BorderSizePixel = 0
        secDivider.ZIndex = 13
        secDivider.Parent = card

        table.insert(allSectionCards, card)

        local itemOrder = 1
        local SecApi = {}

        local function registerSearchItem(frame: Frame, itemName: string, extraText: string?)
            table.insert(allSearchables, {
                Frame = frame,
                Card = card,
                SearchText = string.lower(cleanTitle .. " " .. secTitle .. " " .. itemName .. " " .. (extraText or "")),
            })
        end

        -- 1. TOGGLE (with optional inline Keybind badge)
        function SecApi:Toggle(opts: {
            Name: string?,
            Desc: string?,
            Default: boolean?,
            Keybind: any?,
            KeyHoldOnly: boolean?,
            Flag: string?,
            SaveIgnore: boolean?,
            Callback: ((boolean) -> ())?,
            KeyChanged: ((any) -> ())?,
        })
            opts = opts or {}
            itemOrder += 1
            local nameStr = tostring(opts.Name or "Toggle")
            local descStr = opts.Desc and tostring(opts.Desc) or nil
            local state = opts.Default == true
            local hasInlineKey = opts.Keybind ~= nil or opts.KeyChanged ~= nil or opts.KeyHoldOnly == true
            local inlineBind: any = (opts.Keybind ~= false and opts.Keybind ~= "None") and opts.Keybind or nil
            local listeningBind = false
            if state then
                incrementActiveCount(1)
            end

            local rightReserve = hasInlineKey and -106 or -56
            local row = Instance.new("TextButton")
            row.Name = "Toggle_" .. nameStr
            row.LayoutOrder = itemOrder
            row.Size = UDim2.new(1, 0, 0, descStr and 42 or 28)
            row.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
            row.BackgroundTransparency = 0.55
            row.Text = ""
            row.AutoButtonColor = false
            row.ZIndex = 13
            row.Parent = card

            local rCorner = Instance.new("UICorner")
            rCorner.CornerRadius = UDim.new(0, 6)
            rCorner.Parent = row

            local titleObj = Instance.new("TextLabel")
            titleObj.Position = descStr and UDim2.fromOffset(8, 3) or UDim2.fromOffset(8, 0)
            titleObj.Size = UDim2.new(1, rightReserve, 0, descStr and 18 or 28)
            titleObj.BackgroundTransparency = 1
            titleObj.Text = nameStr
            titleObj.TextSize = 13
            titleObj.TextColor3 = state and PALETTE.TextPrimary or PALETTE.TextSecondary
            titleObj.TextXAlignment = Enum.TextXAlignment.Left
            titleObj.TextTruncate = Enum.TextTruncate.AtEnd
            titleObj.ZIndex = 14
            titleObj.Parent = row
            applySarabun(titleObj, Enum.FontWeight.Medium)

            if descStr then
                local dLbl = Instance.new("TextLabel")
                dLbl.Position = UDim2.fromOffset(8, 21)
                dLbl.Size = UDim2.new(1, rightReserve, 0, 16)
                dLbl.BackgroundTransparency = 1
                dLbl.Text = descStr
                dLbl.TextSize = 11
                dLbl.TextColor3 = PALETTE.TextMuted
                dLbl.TextXAlignment = Enum.TextXAlignment.Left
                dLbl.TextTruncate = Enum.TextTruncate.AtEnd
                dLbl.ZIndex = 14
                dLbl.Parent = row
                applySarabun(dLbl, Enum.FontWeight.Regular)
            end

            local keyChip: TextButton? = nil
            local keyChipStroke: UIStroke? = nil
            if hasInlineKey then
                local kc = Instance.new("TextButton")
                kc.AnchorPoint = Vector2.new(1, 0.5)
                kc.Position = UDim2.new(1, -50, 0.5, 0)
                kc.Size = UDim2.fromOffset(48, 19)
                kc.BackgroundColor3 = PALETTE.InputBg
                kc.Text = formatBindShort(inlineBind)
                kc.TextSize = 10
                kc.TextColor3 = PALETTE.TextSecondary
                kc.AutoButtonColor = false
                kc.ZIndex = 15
                kc.Parent = row
                applySarabun(kc, Enum.FontWeight.SemiBold)

                local kCorn = Instance.new("UICorner")
                kCorn.CornerRadius = UDim.new(0, 4)
                kCorn.Parent = kc
                local kStr = Instance.new("UIStroke")
                kStr.Thickness = 1
                kStr.Color = PALETTE.Border
                kStr.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
                kStr.Parent = kc
                keyChip = kc
                keyChipStroke = kStr
            end

            local switchBg = Instance.new("Frame")
            switchBg.AnchorPoint = Vector2.new(1, 0.5)
            switchBg.Position = UDim2.new(1, -8, 0.5, 0)
            switchBg.Size = UDim2.fromOffset(36, 18)
            switchBg.BackgroundColor3 = state and currentTheme.C1 or PALETTE.TrackBg
            switchBg.BorderSizePixel = 0
            switchBg.ZIndex = 14
            switchBg.Parent = row

            local swCorner = Instance.new("UICorner")
            swCorner.CornerRadius = UDim.new(1, 0)
            swCorner.Parent = switchBg

            local swStroke = Instance.new("UIStroke")
            swStroke.Thickness = 1
            swStroke.Color = state and currentTheme.C1 or PALETTE.BorderBright
            swStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            swStroke.Parent = switchBg

            local thumb = Instance.new("Frame")
            thumb.Size = UDim2.fromOffset(12, 12)
            thumb.AnchorPoint = Vector2.new(0, 0.5)
            thumb.Position = state and UDim2.new(1, -15, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
            thumb.BackgroundColor3 = PALETTE.White
            thumb.BorderSizePixel = 0
            thumb.ZIndex = 15
            thumb.Parent = switchBg
            local thCorner = Instance.new("UICorner")
            thCorner.CornerRadius = UDim.new(1, 0)
            thCorner.Parent = thumb

            local function applyVisual(val: boolean)
                TweenService:Create(switchBg, TweenInfo.new(0.15), {
                    BackgroundColor3 = val and currentTheme.C1 or PALETTE.TrackBg,
                }):Play()
                swStroke.Color = val and currentTheme.C1 or PALETTE.BorderBright
                TweenService:Create(thumb, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                    Position = val and UDim2.new(1, -15, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
                }):Play()
                titleObj.TextColor3 = val and PALETTE.TextPrimary or PALETTE.TextSecondary
            end

            RegisterAccent(function(theme)
                if state then
                    switchBg.BackgroundColor3 = theme.C1
                    swStroke.Color = theme.C1
                end
            end)

            local toggleApi = {}
            function toggleApi:Set(val: boolean, suppressCallback: boolean?)
                local nextState = val == true
                if nextState == state then
                    return
                end
                state = nextState
                incrementActiveCount(state and 1 or -1)
                applyVisual(state)
                if not suppressCallback then
                    safeCallback(opts.Callback, state)
                end
            end
            function toggleApi:Get(): boolean
                return state
            end
            function toggleApi:GetKey(): any
                return inlineBind
            end
            function toggleApi:SetKey(newBind: any)
                inlineBind = newBind
                if keyChip then
                    keyChip.Text = formatBindShort(inlineBind)
                end
                if keyChipStroke then
                    keyChipStroke.Color = PALETTE.Border
                end
                if opts.KeyChanged then
                    safeCallback(opts.KeyChanged, inlineBind)
                end
            end

            mainMaid:GiveTask(row.MouseButton1Click:Connect(function()
                toggleApi:Set(not state)
            end))

            if keyChip and keyChipStroke then
                mainMaid:GiveTask(keyChip.MouseButton1Click:Connect(function()
                    listeningBind = true
                    keyChip.Text = "..."
                    keyChipStroke.Color = currentTheme.C1
                end))
                mainMaid:GiveTask(UserInputService.InputBegan:Connect(function(input, gp)
                    if listeningBind then
                        if input.KeyCode == Enum.KeyCode.Escape then
                            listeningBind = false
                            toggleApi:SetKey(nil)
                            return
                        end
                        if input.KeyCode ~= Enum.KeyCode.Unknown then
                            listeningBind = false
                            toggleApi:SetKey(input.KeyCode)
                            return
                        elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.MouseButton3 then
                            listeningBind = false
                            toggleApi:SetKey(input.UserInputType)
                            return
                        end
                        return
                    end
                    if not opts.KeyHoldOnly and typeof(inlineBind) == "EnumItem" and not UserInputService:GetFocusedTextBox() then
                        local isAlt = (inlineBind == Enum.KeyCode.RightAlt or inlineBind == Enum.KeyCode.LeftAlt)
                        if (not gp or isAlt) and (input.KeyCode == inlineBind or input.UserInputType == inlineBind) then
                            toggleApi:Set(not state)
                        end
                    end
                end))
                registerConfigEntry(
                    makeConfigKey(opts.Flag and (opts.Flag .. "_Key") or nil, cleanTitle .. "/" .. secTitle .. "/" .. nameStr .. "_Key"),
                    function() return formatBindShort(inlineBind) end,
                    function(v) toggleApi:SetKey(parseBindString(v)) end,
                    "Keybind",
                    opts.SaveIgnore
                )
            end

            registerSearchItem(row, nameStr, descStr)
            registerConfigEntry(
                makeConfigKey(opts.Flag, cleanTitle .. "/" .. secTitle .. "/" .. nameStr),
                function() return state end,
                function(v) toggleApi:Set(v == true) end,
                "Toggle",
                opts.SaveIgnore
            )

            return toggleApi
        end

        -- 2. SLIDER
        function SecApi:Slider(opts: {
            Name: string?,
            Min: number?,
            Max: number?,
            Step: number?,
            Suffix: string?,
            Default: number?,
            Flag: string?,
            SaveIgnore: boolean?,
            Callback: ((number) -> ())?,
        })
            opts = opts or {}
            itemOrder += 1
            local nameStr = tostring(opts.Name or "Slider")
            local minVal = tonumber(opts.Min) or 0
            local maxVal = tonumber(opts.Max) or 100
            if maxVal <= minVal then
                maxVal = minVal + 1
            end
            local stepVal = tonumber(opts.Step) or 1
            if stepVal <= 0 then
                stepVal = 1
            end
            local suffixStr = tostring(opts.Suffix or "")

            local decimals = 0
            local stepStr = tostring(stepVal)
            local dotIdx = string.find(stepStr, ".", 1, true)
            if dotIdx then
                decimals = #stepStr - dotIdx
            end

            local function snapValue(raw: number): number
                local clamped = math.clamp(raw, minVal, maxVal)
                local stepped = minVal + math.floor((clamped - minVal) / stepVal + 0.5) * stepVal
                local factor = 10 ^ decimals
                return math.clamp(math.floor(stepped * factor + 0.5) / factor, minVal, maxVal)
            end

            local currentVal = snapValue(tonumber(opts.Default) or minVal)

            local wrap = Instance.new("Frame")
            wrap.Name = "Slider_" .. nameStr
            wrap.LayoutOrder = itemOrder
            wrap.Size = UDim2.new(1, 0, 0, 44)
            wrap.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
            wrap.BackgroundTransparency = 0.55
            wrap.BorderSizePixel = 0
            wrap.ZIndex = 13
            wrap.Parent = card

            local wCorner = Instance.new("UICorner")
            wCorner.CornerRadius = UDim.new(0, 6)
            wCorner.Parent = wrap

            local nameLbl = Instance.new("TextLabel")
            nameLbl.Position = UDim2.fromOffset(8, 4)
            nameLbl.Size = UDim2.new(1, -96, 0, 18)
            nameLbl.BackgroundTransparency = 1
            nameLbl.Text = nameStr
            nameLbl.TextSize = 12
            nameLbl.TextColor3 = PALETTE.TextSecondary
            nameLbl.TextXAlignment = Enum.TextXAlignment.Left
            nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
            nameLbl.ZIndex = 14
            nameLbl.Parent = wrap
            applySarabun(nameLbl, Enum.FontWeight.Medium)

            local valLbl = Instance.new("TextLabel")
            valLbl.AnchorPoint = Vector2.new(1, 0)
            valLbl.Position = UDim2.new(1, -8, 0, 4)
            valLbl.Size = UDim2.fromOffset(82, 18)
            valLbl.BackgroundTransparency = 1
            valLbl.Text = tostring(currentVal) .. suffixStr
            valLbl.TextSize = 12
            valLbl.TextColor3 = currentTheme.C1
            valLbl.TextXAlignment = Enum.TextXAlignment.Right
            valLbl.ZIndex = 14
            valLbl.Parent = wrap
            applySarabun(valLbl, Enum.FontWeight.SemiBold)

            local trackHit = Instance.new("TextButton")
            trackHit.Size = UDim2.new(1, -16, 0, 18)
            trackHit.Position = UDim2.fromOffset(8, 22)
            trackHit.BackgroundTransparency = 1
            trackHit.Text = ""
            trackHit.AutoButtonColor = false
            trackHit.ZIndex = 14
            trackHit.Parent = wrap

            local trackBar = Instance.new("Frame")
            trackBar.AnchorPoint = Vector2.new(0, 0.5)
            trackBar.Position = UDim2.new(0, 0, 0.5, 0)
            trackBar.Size = UDim2.new(1, 0, 0, 6)
            trackBar.BackgroundColor3 = PALETTE.TrackBg
            trackBar.BorderSizePixel = 0
            trackBar.ZIndex = 14
            trackBar.Parent = trackHit
            local tbCorner = Instance.new("UICorner")
            tbCorner.CornerRadius = UDim.new(1, 0)
            tbCorner.Parent = trackBar

            local fillBar = Instance.new("Frame")
            fillBar.Size = UDim2.new((currentVal - minVal) / (maxVal - minVal), 0, 1, 0)
            fillBar.BackgroundColor3 = currentTheme.C1
            fillBar.BorderSizePixel = 0
            fillBar.ZIndex = 15
            fillBar.Parent = trackBar
            local fbCorner = Instance.new("UICorner")
            fbCorner.CornerRadius = UDim.new(1, 0)
            fbCorner.Parent = fillBar

            local knob = Instance.new("Frame")
            knob.AnchorPoint = Vector2.new(0.5, 0.5)
            knob.Position = UDim2.new((currentVal - minVal) / (maxVal - minVal), 0, 0.5, 0)
            knob.Size = UDim2.fromOffset(12, 12)
            knob.BackgroundColor3 = PALETTE.White
            knob.BorderSizePixel = 0
            knob.ZIndex = 16
            knob.Parent = trackBar
            local kCorner = Instance.new("UICorner")
            kCorner.CornerRadius = UDim.new(1, 0)
            kCorner.Parent = knob
            local kStroke = Instance.new("UIStroke")
            kStroke.Thickness = 1.5
            kStroke.Color = currentTheme.C1
            kStroke.Parent = knob

            RegisterAccent(function(theme)
                valLbl.TextColor3 = theme.C1
                fillBar.BackgroundColor3 = theme.C1
                kStroke.Color = theme.C1
            end)

            local sliderApi = {}
            function sliderApi:Set(val: number, suppressCallback: boolean?)
                local nextVal = snapValue(tonumber(val) or minVal)
                currentVal = nextVal
                local ratio = math.clamp((currentVal - minVal) / (maxVal - minVal), 0, 1)
                fillBar.Size = UDim2.new(ratio, 0, 1, 0)
                knob.Position = UDim2.new(ratio, 0, 0.5, 0)
                valLbl.Text = tostring(currentVal) .. suffixStr
                if not suppressCallback then
                    safeCallback(opts.Callback, currentVal)
                end
            end
            function sliderApi:Get(): number
                return currentVal
            end

            local sliding = false
            local function updateFromInputX(posX: number)
                local absX = trackBar.AbsolutePosition.X
                local absW = math.max(1, trackBar.AbsoluteSize.X)
                local ratio = math.clamp((posX - absX) / absW, 0, 1)
                local targetVal = minVal + ratio * (maxVal - minVal)
                local snapped = snapValue(targetVal)
                if snapped ~= currentVal then
                    sliderApi:Set(snapped, false)
                end
            end

            mainMaid:GiveTask(trackHit.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    sliding = true
                    updateFromInputX(input.Position.X)
                end
            end))
            mainMaid:GiveTask(UserInputService.InputChanged:Connect(function(input)
                if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                    updateFromInputX(input.Position.X)
                end
            end))
            mainMaid:GiveTask(UserInputService.InputEnded:Connect(function(input)
                if sliding and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
                    sliding = false
                end
            end))

            registerSearchItem(wrap, nameStr, nil)
            registerConfigEntry(
                makeConfigKey(opts.Flag, cleanTitle .. "/" .. secTitle .. "/" .. nameStr),
                function() return currentVal end,
                function(v) sliderApi:Set(tonumber(v) or minVal) end,
                "Slider",
                opts.SaveIgnore
            )

            return sliderApi
        end

        -- 3. DROPDOWN (Single or Multi)
        function SecApi:Dropdown(opts: {
            Name: string?,
            Options: { string }?,
            Default: any,
            Multi: boolean?,
            Flag: string?,
            SaveIgnore: boolean?,
            Callback: ((any) -> ())?,
        })
            opts = opts or {}
            itemOrder += 1
            local nameStr = tostring(opts.Name or "Dropdown")
            local isMulti = opts.Multi == true
            local optionsList: { string } = {}
            for _, o in ipairs(opts.Options or {}) do
                table.insert(optionsList, tostring(o))
            end

            local selectedSingle: string = ""
            local selectedMulti: { [string]: boolean } = {}
            if isMulti then
                if type(opts.Default) == "table" then
                    for k, v in pairs(opts.Default) do
                        if type(k) == "number" then
                            selectedMulti[tostring(v)] = true
                        elseif v == true then
                            selectedMulti[tostring(k)] = true
                        end
                    end
                end
            else
                if opts.Default ~= nil then
                    selectedSingle = tostring(opts.Default)
                elseif optionsList[1] then
                    selectedSingle = optionsList[1]
                else
                    selectedSingle = "--"
                end
            end

            local function formatSummary(): string
                if not isMulti then
                    return selectedSingle ~= "" and selectedSingle or "--"
                end
                local picked = {}
                for _, o in ipairs(optionsList) do
                    if selectedMulti[o] then
                        table.insert(picked, o)
                    end
                end
                if #picked == 0 then
                    return "--"
                end
                if #picked <= 2 then
                    return table.concat(picked, ", ")
                end
                return picked[1] .. ", +" .. tostring(#picked - 1)
            end

            local wrap = Instance.new("Frame")
            wrap.Name = "Dropdown_" .. nameStr
            wrap.LayoutOrder = itemOrder
            wrap.Size = UDim2.new(1, 0, 0, 48)
            wrap.BackgroundTransparency = 1
            wrap.ZIndex = 13
            wrap.Parent = card

            local lbl = Instance.new("TextLabel")
            lbl.Position = UDim2.fromOffset(2, 0)
            lbl.Size = UDim2.new(1, -4, 0, 16)
            lbl.BackgroundTransparency = 1
            lbl.Text = nameStr
            lbl.TextSize = 12
            lbl.TextColor3 = PALETTE.TextSecondary
            lbl.TextXAlignment = Enum.TextXAlignment.Left
            lbl.TextTruncate = Enum.TextTruncate.AtEnd
            lbl.ZIndex = 14
            lbl.Parent = wrap
            applySarabun(lbl, Enum.FontWeight.Medium)

            local dropBtn = Instance.new("TextButton")
            dropBtn.Position = UDim2.fromOffset(0, 18)
            dropBtn.Size = UDim2.new(1, 0, 0, 28)
            dropBtn.BackgroundColor3 = PALETTE.InputBg
            dropBtn.Text = ""
            dropBtn.AutoButtonColor = false
            dropBtn.ZIndex = 14
            dropBtn.Parent = wrap

            local dCorner = Instance.new("UICorner")
            dCorner.CornerRadius = UDim.new(0, 6)
            dCorner.Parent = dropBtn

            local dStroke = Instance.new("UIStroke")
            dStroke.Thickness = 1
            dStroke.Color = PALETTE.Border
            dStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            dStroke.Parent = dropBtn

            local valText = Instance.new("TextLabel")
            valText.Position = UDim2.fromOffset(8, 0)
            valText.Size = UDim2.new(1, -28, 1, 0)
            valText.BackgroundTransparency = 1
            valText.Text = formatSummary()
            valText.TextSize = 12
            valText.TextColor3 = PALETTE.TextPrimary
            valText.TextXAlignment = Enum.TextXAlignment.Left
            valText.TextTruncate = Enum.TextTruncate.AtEnd
            valText.ZIndex = 15
            valText.Parent = dropBtn
            applySarabun(valText, Enum.FontWeight.Regular)

            local arrow = Instance.new("TextLabel")
            arrow.AnchorPoint = Vector2.new(1, 0.5)
            arrow.Position = UDim2.new(1, -8, 0.5, 0)
            arrow.Size = UDim2.fromOffset(14, 14)
            arrow.BackgroundTransparency = 1
            arrow.Text = "v"
            arrow.TextSize = 11
            arrow.TextColor3 = PALETTE.TextMuted
            arrow.ZIndex = 15
            arrow.Parent = dropBtn
            applySarabun(arrow, Enum.FontWeight.Bold)

            -- Floating menu parented on container (above ScrollFrame clipping)
            local menuFrame = Instance.new("ScrollingFrame")
            menuFrame.Name = "DropMenu_" .. nameStr
            menuFrame.Size = UDim2.fromOffset(220, 120)
            menuFrame.BackgroundColor3 = PALETTE.HeaderBg
            menuFrame.BorderSizePixel = 0
            menuFrame.CanvasSize = UDim2.fromOffset(0, 0)
            menuFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
            menuFrame.ScrollingDirection = Enum.ScrollingDirection.Y
            menuFrame.ScrollBarThickness = 3
            menuFrame.ScrollBarImageColor3 = currentTheme.C1
            menuFrame.Visible = false
            menuFrame.ZIndex = 130
            menuFrame.Parent = container

            local mCorner = Instance.new("UICorner")
            mCorner.CornerRadius = UDim.new(0, 6)
            mCorner.Parent = menuFrame

            local mStroke = Instance.new("UIStroke")
            mStroke.Thickness = 1.2
            mStroke.Color = currentTheme.C1
            mStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            mStroke.Parent = menuFrame

            local mPad = Instance.new("UIPadding")
            mPad.PaddingTop = UDim.new(0, 4)
            mPad.PaddingBottom = UDim.new(0, 4)
            mPad.PaddingLeft = UDim.new(0, 4)
            mPad.PaddingRight = UDim.new(0, 6)
            mPad.Parent = menuFrame

            local mLayout = Instance.new("UIListLayout")
            mLayout.SortOrder = Enum.SortOrder.LayoutOrder
            mLayout.Padding = UDim.new(0, 3)
            mLayout.Parent = menuFrame

            RegisterAccent(function(theme)
                menuFrame.ScrollBarImageColor3 = theme.C1
                mStroke.Color = theme.C1
            end)

            local dropApi = {}

            local function rebuildOptions()
                for _, ch in ipairs(menuFrame:GetChildren()) do
                    if ch:IsA("TextButton") then
                        ch:Destroy()
                    end
                end
                for idx, optText in ipairs(optionsList) do
                    local isSel = isMulti and (selectedMulti[optText] == true) or (selectedSingle == optText)
                    local optBtn = Instance.new("TextButton")
                    optBtn.LayoutOrder = idx
                    optBtn.Size = UDim2.new(1, 0, 0, 24)
                    optBtn.BackgroundColor3 = isSel and Color3.fromRGB(42, 42, 48) or PALETTE.CardBg
                    optBtn.Text = isMulti and ((isSel and "[x] " or "[ ] ") .. optText) or ("  " .. optText)
                    optBtn.TextSize = 12
                    optBtn.TextColor3 = isSel and currentTheme.C1 or PALETTE.TextSecondary
                    optBtn.TextXAlignment = Enum.TextXAlignment.Left
                    optBtn.TextTruncate = Enum.TextTruncate.AtEnd
                    optBtn.AutoButtonColor = false
                    optBtn.ZIndex = 131
                    optBtn.Parent = menuFrame
                    applySarabun(optBtn, isSel and Enum.FontWeight.SemiBold or Enum.FontWeight.Regular)

                    local oCorner = Instance.new("UICorner")
                    oCorner.CornerRadius = UDim.new(0, 4)
                    oCorner.Parent = optBtn

                    optBtn.MouseButton1Click:Connect(function()
                        if isMulti then
                            selectedMulti[optText] = not (selectedMulti[optText] == true)
                            if not selectedMulti[optText] then
                                selectedMulti[optText] = nil
                            end
                            valText.Text = formatSummary()
                            rebuildOptions()
                            safeCallback(opts.Callback, selectedMulti)
                        else
                            selectedSingle = optText
                            valText.Text = formatSummary()
                            closeActivePopup()
                            rebuildOptions()
                            safeCallback(opts.Callback, selectedSingle)
                        end
                    end)
                end
            end

            function dropApi:Set(val: any, suppressCallback: boolean?)
                if isMulti then
                    selectedMulti = {}
                    if type(val) == "table" then
                        for k, v in pairs(val) do
                            if type(k) == "number" then
                                selectedMulti[tostring(v)] = true
                            elseif v == true then
                                selectedMulti[tostring(k)] = true
                            end
                        end
                    end
                    valText.Text = formatSummary()
                    rebuildOptions()
                    if not suppressCallback then
                        safeCallback(opts.Callback, selectedMulti)
                    end
                else
                    selectedSingle = tostring(val or "--")
                    valText.Text = formatSummary()
                    rebuildOptions()
                    if not suppressCallback then
                        safeCallback(opts.Callback, selectedSingle)
                    end
                end
            end

            function dropApi:Get(): any
                return isMulti and selectedMulti or selectedSingle
            end

            function dropApi:SetOptions(newOpts: { string })
                optionsList = {}
                for _, o in ipairs(newOpts or {}) do
                    table.insert(optionsList, tostring(o))
                end
                if not isMulti then
                    if not table.find(optionsList, selectedSingle) and optionsList[1] then
                        selectedSingle = optionsList[1]
                    elseif #optionsList == 0 then
                        selectedSingle = "--"
                    end
                end
                valText.Text = formatSummary()
                rebuildOptions()
            end

            rebuildOptions()

            mainMaid:GiveTask(dropBtn.MouseButton1Click:Connect(function()
                if activePopupFrame == menuFrame and menuFrame.Visible then
                    closeActivePopup()
                    return
                end
                closeActivePopup()
                local sc = math.max(0.1, uiScaleObj.Scale)
                local cPos = container.AbsolutePosition
                local bPos = dropBtn.AbsolutePosition
                local bSize = dropBtn.AbsoluteSize
                local relX = (bPos.X - cPos.X) / sc
                local relY = ((bPos.Y + bSize.Y + 4) - cPos.Y) / sc
                local width = math.max(120, bSize.X / sc)
                local desiredH = math.clamp(#optionsList * 27 + 10, 36, 175)
                local winH = container.AbsoluteSize.Y / sc
                if relY + desiredH > winH - 12 then
                    relY = math.max(46, ((bPos.Y - 4) - cPos.Y) / sc - desiredH)
                end
                menuFrame.Position = UDim2.fromOffset(relX, relY)
                menuFrame.Size = UDim2.fromOffset(width, desiredH)
                menuFrame.Visible = true
                popupOverlay.Visible = true
                activePopupFrame = menuFrame
            end))

            registerSearchItem(wrap, nameStr, nil)
            registerConfigEntry(
                makeConfigKey(opts.Flag, cleanTitle .. "/" .. secTitle .. "/" .. nameStr),
                function() return isMulti and selectedMulti or selectedSingle end,
                function(v) dropApi:Set(v) end,
                "Dropdown",
                opts.SaveIgnore
            )

            return dropApi
        end

        -- 4. BUTTON
        function SecApi:Button(opts: { Name: string?, Desc: string?, Callback: (() -> ())? })
            opts = opts or {}
            itemOrder += 1
            local nameStr = tostring(opts.Name or "Button")

            local btn = Instance.new("TextButton")
            btn.Name = "Button_" .. nameStr
            btn.LayoutOrder = itemOrder
            btn.Size = UDim2.new(1, 0, 0, 29)
            btn.BackgroundColor3 = PALETTE.ControlBg
            btn.Text = nameStr
            btn.TextSize = 12
            btn.TextColor3 = PALETTE.TextPrimary
            btn.AutoButtonColor = false
            btn.TextTruncate = Enum.TextTruncate.AtEnd
            btn.ZIndex = 13
            btn.Parent = card
            applySarabun(btn, Enum.FontWeight.SemiBold)

            local bCorner = Instance.new("UICorner")
            bCorner.CornerRadius = UDim.new(0, 6)
            bCorner.Parent = btn

            local bStroke = Instance.new("UIStroke")
            bStroke.Thickness = 1
            bStroke.Color = PALETTE.Border
            bStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            bStroke.Parent = btn

            mainMaid:GiveTask(btn.MouseEnter:Connect(function()
                TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = Color3.fromRGB(46, 46, 54) }):Play()
                bStroke.Color = currentTheme.C1
            end))
            mainMaid:GiveTask(btn.MouseLeave:Connect(function()
                TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = PALETTE.ControlBg }):Play()
                bStroke.Color = PALETTE.Border
            end))
            mainMaid:GiveTask(btn.MouseButton1Click:Connect(function()
                safeCallback(opts.Callback)
            end))

            registerSearchItem(btn, nameStr, opts.Desc)
            return btn
        end

        -- 5. KEYBIND
        function SecApi:Keybind(opts: {
            Name: string?,
            Default: Enum.KeyCode | Enum.UserInputType | nil,
            Flag: string?,
            SaveIgnore: boolean?,
            Changed: ((any) -> ())?,
            Callback: ((any) -> ())?,
        })
            opts = opts or {}
            itemOrder += 1
            local nameStr = tostring(opts.Name or "Keybind")
            local currentBind: any = opts.Default or Enum.KeyCode.RightAlt
            local listening = false

            local function formatBind(bind: any): string
                if bind == nil or bind == "None" then
                    return "None"
                end
                if typeof(bind) == "EnumItem" then
                    if bind == Enum.UserInputType.MouseButton2 then
                        return "MB2"
                    elseif bind == Enum.UserInputType.MouseButton1 then
                        return "MB1"
                    elseif bind == Enum.UserInputType.MouseButton3 then
                        return "MB3"
                    end
                    return bind.Name
                end
                return tostring(bind)
            end

            local row = Instance.new("Frame")
            row.Name = "Keybind_" .. nameStr
            row.LayoutOrder = itemOrder
            row.Size = UDim2.new(1, 0, 0, 28)
            row.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
            row.BackgroundTransparency = 0.55
            row.BorderSizePixel = 0
            row.ZIndex = 13
            row.Parent = card
            local rCorner = Instance.new("UICorner")
            rCorner.CornerRadius = UDim.new(0, 6)
            rCorner.Parent = row

            local lbl = Instance.new("TextLabel")
            lbl.Position = UDim2.fromOffset(8, 0)
            lbl.Size = UDim2.new(1, -86, 1, 0)
            lbl.BackgroundTransparency = 1
            lbl.Text = nameStr
            lbl.TextSize = 12
            lbl.TextColor3 = PALETTE.TextSecondary
            lbl.TextXAlignment = Enum.TextXAlignment.Left
            lbl.TextTruncate = Enum.TextTruncate.AtEnd
            lbl.ZIndex = 14
            lbl.Parent = row
            applySarabun(lbl, Enum.FontWeight.Medium)

            local bindBtn = Instance.new("TextButton")
            bindBtn.AnchorPoint = Vector2.new(1, 0.5)
            bindBtn.Position = UDim2.new(1, -6, 0.5, 0)
            bindBtn.Size = UDim2.fromOffset(72, 22)
            bindBtn.BackgroundColor3 = PALETTE.InputBg
            bindBtn.Text = formatBind(currentBind)
            bindBtn.TextSize = 11
            bindBtn.TextColor3 = PALETTE.TextPrimary
            bindBtn.AutoButtonColor = false
            bindBtn.ZIndex = 14
            bindBtn.Parent = row
            applySarabun(bindBtn, Enum.FontWeight.SemiBold)

            local bCorner = Instance.new("UICorner")
            bCorner.CornerRadius = UDim.new(0, 5)
            bCorner.Parent = bindBtn

            local bStroke = Instance.new("UIStroke")
            bStroke.Thickness = 1
            bStroke.Color = PALETTE.Border
            bStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            bStroke.Parent = bindBtn

            local keyApi = {}
            function keyApi:Set(newKey: any, suppressCallback: boolean?)
                currentBind = newKey
                bindBtn.Text = formatBind(currentBind)
                bStroke.Color = PALETTE.Border
                if not suppressCallback then
                    if opts.Changed then
                        safeCallback(opts.Changed, currentBind)
                    end
                    if opts.Callback then
                        safeCallback(opts.Callback, currentBind)
                    end
                end
            end
            function keyApi:Get(): any
                return currentBind
            end

            mainMaid:GiveTask(bindBtn.MouseButton1Click:Connect(function()
                listening = true
                bindBtn.Text = "..."
                bStroke.Color = currentTheme.C1
            end))

            mainMaid:GiveTask(UserInputService.InputBegan:Connect(function(input, gp)
                if listening then
                    if input.KeyCode == Enum.KeyCode.Escape then
                        listening = false
                        keyApi:Set(nil)
                        return
                    end
                    if input.KeyCode ~= Enum.KeyCode.Unknown then
                        listening = false
                        keyApi:Set(input.KeyCode)
                        return
                    elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.MouseButton3 then
                        listening = false
                        keyApi:Set(input.UserInputType)
                        return
                    end
                    return
                end

                if gp and not (currentBind == Enum.KeyCode.RightAlt or currentBind == Enum.KeyCode.LeftAlt) then
                    return
                end
                if typeof(currentBind) == "EnumItem" and opts.Callback then
                    if (input.KeyCode == currentBind or input.UserInputType == currentBind) then
                        safeCallback(opts.Callback, currentBind)
                    end
                end
            end))

            registerSearchItem(row, nameStr, nil)
            registerConfigEntry(
                makeConfigKey(opts.Flag, cleanTitle .. "/" .. secTitle .. "/" .. nameStr),
                function() return formatBind(currentBind) end,
                function(v)
                    if type(v) == "string" then
                        if v == "None" then
                            keyApi:Set(nil, false)
                        elseif v == "MB2" then
                            keyApi:Set(Enum.UserInputType.MouseButton2, false)
                        elseif v == "MB3" then
                            keyApi:Set(Enum.UserInputType.MouseButton3, false)
                        else
                            local ok, kc = pcall(function() return Enum.KeyCode:FromName(v) end)
                            if ok and kc then
                                keyApi:Set(kc, false)
                            end
                        end
                    end
                end,
                "Keybind",
                opts.SaveIgnore
            )

            return keyApi
        end

        -- 6. TEXTBOX
        function SecApi:TextBox(opts: {
            Name: string?,
            Default: string?,
            Placeholder: string?,
            Flag: string?,
            SaveIgnore: boolean?,
            Callback: ((string) -> ())?,
        })
            opts = opts or {}
            itemOrder += 1
            local nameStr = tostring(opts.Name or "Input")

            local wrap = Instance.new("Frame")
            wrap.Name = "TextBox_" .. nameStr
            wrap.LayoutOrder = itemOrder
            wrap.Size = UDim2.new(1, 0, 0, 48)
            wrap.BackgroundTransparency = 1
            wrap.ZIndex = 13
            wrap.Parent = card

            local lbl = Instance.new("TextLabel")
            lbl.Position = UDim2.fromOffset(2, 0)
            lbl.Size = UDim2.new(1, -4, 0, 16)
            lbl.BackgroundTransparency = 1
            lbl.Text = nameStr
            lbl.TextSize = 12
            lbl.TextColor3 = PALETTE.TextSecondary
            lbl.TextXAlignment = Enum.TextXAlignment.Left
            lbl.TextTruncate = Enum.TextTruncate.AtEnd
            lbl.ZIndex = 14
            lbl.Parent = wrap
            applySarabun(lbl, Enum.FontWeight.Medium)

            local boxFrame = Instance.new("Frame")
            boxFrame.Position = UDim2.fromOffset(0, 18)
            boxFrame.Size = UDim2.new(1, 0, 0, 28)
            boxFrame.BackgroundColor3 = PALETTE.InputBg
            boxFrame.BorderSizePixel = 0
            boxFrame.ZIndex = 14
            boxFrame.Parent = wrap
            local bfCorner = Instance.new("UICorner")
            bfCorner.CornerRadius = UDim.new(0, 6)
            bfCorner.Parent = boxFrame
            local bfStroke = Instance.new("UIStroke")
            bfStroke.Thickness = 1
            bfStroke.Color = PALETTE.Border
            bfStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            bfStroke.Parent = boxFrame

            local box = Instance.new("TextBox")
            box.Position = UDim2.fromOffset(8, 0)
            box.Size = UDim2.new(1, -16, 1, 0)
            box.BackgroundTransparency = 1
            box.Text = tostring(opts.Default or "")
            box.PlaceholderText = tostring(opts.Placeholder or "")
            box.PlaceholderColor3 = PALETTE.TextMuted
            box.TextColor3 = PALETTE.TextPrimary
            box.TextSize = 12
            box.TextXAlignment = Enum.TextXAlignment.Left
            box.ClearTextOnFocus = false
            box.ZIndex = 15
            box.Parent = boxFrame
            applySarabun(box, Enum.FontWeight.Regular)

            local tbApi = {}
            function tbApi:Set(val: string, suppressCallback: boolean?)
                box.Text = tostring(val or "")
                if not suppressCallback then
                    safeCallback(opts.Callback, box.Text)
                end
            end
            function tbApi:Get(): string
                return box.Text
            end

            mainMaid:GiveTask(box.Focused:Connect(function()
                bfStroke.Color = currentTheme.C1
            end))
            mainMaid:GiveTask(box.FocusLost:Connect(function()
                bfStroke.Color = PALETTE.Border
                safeCallback(opts.Callback, box.Text)
            end))

            registerSearchItem(wrap, nameStr, nil)
            registerConfigEntry(
                makeConfigKey(opts.Flag, cleanTitle .. "/" .. secTitle .. "/" .. nameStr),
                function() return box.Text end,
                function(v) tbApi:Set(tostring(v or "")) end,
                "TextBox",
                opts.SaveIgnore
            )

            return tbApi
        end

        -- 7. COLORPICKER
        function SecApi:ColorPicker(opts: {
            Name: string?,
            Default: Color3?,
            Flag: string?,
            SaveIgnore: boolean?,
            Callback: ((Color3) -> ())?,
        })
            opts = opts or {}
            itemOrder += 1
            local nameStr = tostring(opts.Name or "Color")
            local currentColor: Color3 = opts.Default or currentTheme.C1

            local row = Instance.new("Frame")
            row.Name = "Color_" .. nameStr
            row.LayoutOrder = itemOrder
            row.Size = UDim2.new(1, 0, 0, 28)
            row.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
            row.BackgroundTransparency = 0.55
            row.BorderSizePixel = 0
            row.ZIndex = 13
            row.Parent = card
            local rCorner = Instance.new("UICorner")
            rCorner.CornerRadius = UDim.new(0, 6)
            rCorner.Parent = row

            local lbl = Instance.new("TextLabel")
            lbl.Position = UDim2.fromOffset(8, 0)
            lbl.Size = UDim2.new(1, -56, 1, 0)
            lbl.BackgroundTransparency = 1
            lbl.Text = nameStr
            lbl.TextSize = 12
            lbl.TextColor3 = PALETTE.TextSecondary
            lbl.TextXAlignment = Enum.TextXAlignment.Left
            lbl.TextTruncate = Enum.TextTruncate.AtEnd
            lbl.ZIndex = 14
            lbl.Parent = row
            applySarabun(lbl, Enum.FontWeight.Medium)

            local swatchBtn = Instance.new("TextButton")
            swatchBtn.AnchorPoint = Vector2.new(1, 0.5)
            swatchBtn.Position = UDim2.new(1, -6, 0.5, 0)
            swatchBtn.Size = UDim2.fromOffset(36, 18)
            swatchBtn.BackgroundColor3 = currentColor
            swatchBtn.Text = ""
            swatchBtn.AutoButtonColor = false
            swatchBtn.ZIndex = 14
            swatchBtn.Parent = row
            local sCorner = Instance.new("UICorner")
            sCorner.CornerRadius = UDim.new(0, 4)
            sCorner.Parent = swatchBtn
            local sStroke = Instance.new("UIStroke")
            sStroke.Thickness = 1
            sStroke.Color = PALETTE.BorderBright
            sStroke.Parent = swatchBtn

            local PRESET_COLORS = {
                Color3.fromRGB(250, 104, 11),
                Color3.fromRGB(255, 145, 0),
                Color3.fromRGB(244, 244, 246),
                Color3.fromRGB(160, 165, 174),
                Color3.fromRGB(239, 68, 68),
                Color3.fromRGB(34, 197, 94),
                Color3.fromRGB(59, 130, 246),
                Color3.fromRGB(6, 182, 212),
                Color3.fromRGB(168, 85, 247),
                Color3.fromRGB(250, 204, 21),
            }

            local pickerPopup = Instance.new("Frame")
            pickerPopup.Name = "ColorPopup_" .. nameStr
            pickerPopup.Size = UDim2.fromOffset(196, 80)
            pickerPopup.BackgroundColor3 = PALETTE.HeaderBg
            pickerPopup.BorderSizePixel = 0
            pickerPopup.Visible = false
            pickerPopup.ZIndex = 130
            pickerPopup.Parent = container
            local ppCorner = Instance.new("UICorner")
            ppCorner.CornerRadius = UDim.new(0, 8)
            ppCorner.Parent = pickerPopup
            local ppStroke = Instance.new("UIStroke")
            ppStroke.Thickness = 1.2
            ppStroke.Color = currentTheme.C1
            ppStroke.Parent = pickerPopup

            local grid = Instance.new("UIGridLayout")
            grid.CellSize = UDim2.fromOffset(30, 26)
            grid.CellPadding = UDim2.fromOffset(6, 6)
            grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
            grid.VerticalAlignment = Enum.VerticalAlignment.Center
            grid.Parent = pickerPopup

            local ppPad = Instance.new("UIPadding")
            ppPad.PaddingTop = UDim.new(0, 8)
            ppPad.PaddingBottom = UDim.new(0, 8)
            ppPad.PaddingLeft = UDim.new(0, 8)
            ppPad.PaddingRight = UDim.new(0, 8)
            ppPad.Parent = pickerPopup

            local cpApi = {}
            function cpApi:Set(col: Color3, suppressCallback: boolean?)
                currentColor = col
                swatchBtn.BackgroundColor3 = col
                if not suppressCallback then
                    safeCallback(opts.Callback, currentColor)
                end
            end
            function cpApi:Get(): Color3
                return currentColor
            end

            for _, col in ipairs(PRESET_COLORS) do
                local cell = Instance.new("TextButton")
                cell.BackgroundColor3 = col
                cell.Text = ""
                cell.AutoButtonColor = false
                cell.ZIndex = 131
                cell.Parent = pickerPopup
                local cellCorner = Instance.new("UICorner")
                cellCorner.CornerRadius = UDim.new(0, 5)
                cellCorner.Parent = cell
                cell.MouseButton1Click:Connect(function()
                    cpApi:Set(col)
                    closeActivePopup()
                end)
            end

            mainMaid:GiveTask(swatchBtn.MouseButton1Click:Connect(function()
                if activePopupFrame == pickerPopup and pickerPopup.Visible then
                    closeActivePopup()
                    return
                end
                closeActivePopup()
                local sc = math.max(0.1, uiScaleObj.Scale)
                local cPos = container.AbsolutePosition
                local bPos = swatchBtn.AbsolutePosition
                local relX = math.clamp((bPos.X - cPos.X) / sc - 160, 12, currentWinSize.X - 208)
                local relY = math.clamp(((bPos.Y + 22) - cPos.Y) / sc, 48, currentWinSize.Y - 92)
                pickerPopup.Position = UDim2.fromOffset(relX, relY)
                pickerPopup.Visible = true
                popupOverlay.Visible = true
                activePopupFrame = pickerPopup
            end))

            registerSearchItem(row, nameStr, nil)
            registerConfigEntry(
                makeConfigKey(opts.Flag, cleanTitle .. "/" .. secTitle .. "/" .. nameStr),
                function()
                    return {
                        R = math.floor(currentColor.R * 255 + 0.5),
                        G = math.floor(currentColor.G * 255 + 0.5),
                        B = math.floor(currentColor.B * 255 + 0.5),
                    }
                end,
                function(v)
                    if type(v) == "table" and v.R and v.G and v.B then
                        cpApi:Set(Color3.fromRGB(v.R, v.G, v.B))
                    end
                end,
                "ColorPicker",
                opts.SaveIgnore
            )

            return cpApi
        end

        -- 8. LABEL
        function SecApi:Label(textOrOpts: string | { Text: string? })
            itemOrder += 1
            local txt = type(textOrOpts) == "table" and tostring(textOrOpts.Text or "") or tostring(textOrOpts or "")

            local lbl = Instance.new("TextLabel")
            lbl.Name = "Label_" .. itemOrder
            lbl.LayoutOrder = itemOrder
            lbl.Size = UDim2.new(1, 0, 0, 0)
            lbl.AutomaticSize = Enum.AutomaticSize.Y
            lbl.BackgroundTransparency = 1
            lbl.TextWrapped = true
            lbl.Text = txt
            lbl.TextSize = 12
            lbl.TextColor3 = PALETTE.TextSecondary
            lbl.TextXAlignment = Enum.TextXAlignment.Left
            lbl.ZIndex = 13
            lbl.Parent = card
            applySarabun(lbl, Enum.FontWeight.Regular)

            local lblApi = {}
            function lblApi:Set(newText: string)
                lbl.Text = tostring(newText or "")
            end
            function lblApi:SetText(newText: string)
                lbl.Text = tostring(newText or "")
            end

            registerSearchItem(lbl :: any, txt, nil)
            return lblApi
        end

        return SecApi
    end

    return TabApi
end

-- ------------------------------------------------------------------------------
-- Show / Hide & Global Input Toggle (RightAlt always supported even in UI/chat)
-- ------------------------------------------------------------------------------
function UI:Toggle(targetState: boolean?)
    local nextVisible = if targetState ~= nil then targetState == true else not UI.Visible
    UI.Visible = nextVisible
    closeActivePopup()
    if UI.Visible then
        pcall(updateViewportScaling)
        container.Visible = true
        if UI.Frost > 0 then
            blurEffect.Size = UI.Frost
        end
    else
        container.Visible = false
        blurEffect.Size = 0
    end
end

mainMaid:GiveTask(UserInputService.InputBegan:Connect(function(input, gameProcessed)
    local tk = UI.ToggleKey
    if not tk or input.KeyCode == Enum.KeyCode.Unknown or input.KeyCode ~= tk then
        return
    end
    local isAltKey = (tk == Enum.KeyCode.RightAlt or tk == Enum.KeyCode.LeftAlt)
    if UserInputService:GetFocusedTextBox() then
        return
    end
    if gameProcessed and not isAltKey then
        return
    end
    UI:Toggle()
end))

-- ------------------------------------------------------------------------------
-- Runtime Loop (Orb pulse + FPS/PING + Session Timer, throttled cleanly)
-- ------------------------------------------------------------------------------
do
    local startClock = os.clock()
    local lastMetricsAt = 0
    local frameAccum = 0
    local frameCount = 0
    local cachedFps = 60
    local pulseClock = 0

    mainMaid:GiveTask(RunService.RenderStepped:Connect(function(dt)
        pulseClock += dt
        orbStrokeGrad.Rotation = (orbStrokeGrad.Rotation + dt * 95) % 360
        for _, ring in ipairs(orbRings) do
            local phase = (pulseClock * 0.55 + ring.Phase) % 1
            local s = ORB_SIZE + 26 * phase
            ring.Frame.Size = UDim2.fromOffset(s, s)
            ring.Stroke.Transparency = 0.25 + phase * 0.75
        end

        frameAccum += dt
        frameCount += 1
        local now = os.clock()
        if now - lastMetricsAt >= 0.45 then
            if frameAccum > 0 then
                cachedFps = math.clamp(math.floor(frameCount / frameAccum + 0.5), 1, 999)
            end
            frameAccum = 0
            frameCount = 0
            lastMetricsAt = now

            local pingMs = 0
            pcall(function()
                local dataPing = StatsService.Network.ServerStatsItem["Data Ping"]:GetValue()
                local netPing = localPlayer and (localPlayer:GetNetworkPing() * 1000) or 0
                pingMs = math.max(math.floor(dataPing + 0.5), math.floor(netPing + 0.5))
            end)
            fpsChip.Text = string.format("%d FPS", cachedFps)
            pingChip.Text = string.format("%d ms", pingMs)
            updateFooterSummary(now - startClock)
        end
    end))
end

-- ------------------------------------------------------------------------------
-- Library API Metadata & Built-in Settings + Config Manager Tab
-- ------------------------------------------------------------------------------
function UI:SetTitle(text: string)
    titleLabel.Text = tostring(text or CONFIG.Title)
end

function UI:Destroy()
    closeActivePopup()
    mainMaid:Destroy()
    genv.__INKOSPrism = nil
end

genv.__INKOSPrism = UI

function UI:AddSettingsTab(opts: { ConfigFolder: string? }?)
    opts = opts or {}
    local settingsTab = UI:Tab("SETTINGS")

    local menuSec = settingsTab:Section("INTERFACE & MENU", "Left")
    menuSec:Dropdown({
        Name = "Theme Palette",
        Options = { "Orange", "Mono", "Ice", "Ember" },
        Default = UI.CurrentThemeName,
        SaveIgnore = true,
        Callback = function(themeName)
            UI:SetAccent(themeName)
            UI:SetStatus("Theme updated: " .. tostring(themeName))
        end,
    })
    settingsScaleSlider = menuSec:Slider({
        Name = "UI Scale",
        Min = 50,
        Max = 175,
        Step = 5,
        Default = math.floor(userScaleMultiplier * 100 + 0.5),
        Suffix = "%",
        SaveIgnore = true,
        Callback = function(val)
            userScaleMultiplier = val / 100
            updateViewportScaling()
            saveSettings()
        end,
    })
    menuSec:Slider({
        Name = "Background Frost",
        Min = 0,
        Max = 20,
        Step = 1,
        Default = UI.Frost,
        Suffix = " px",
        SaveIgnore = true,
        Callback = function(val)
            UI.Frost = val
            saveSettings()
            if blurEffect and UI.Visible then
                blurEffect.Size = val
            end
        end,
    })
    menuSec:Keybind({
        Name = "Menu Toggle Key",
        Default = UI.ToggleKey,
        SaveIgnore = true,
        Changed = function(newKey)
            if typeof(newKey) == "EnumItem" then
                UI.ToggleKey = newKey
                saveSettings()
                UI:Notify({ Title = "INKOS", Text = "Menu Key: " .. newKey.Name, Duration = 2.5 })
            end
        end,
    })
    menuSec:Button({
        Name = "Unload / Destroy UI",
        Callback = function()
            UI:Destroy()
        end,
    })

    -- Universal Config Manager
    local cfgRoot = "INKOSConfigs"
    local subFolder = tostring(opts.ConfigFolder or ("Place_" .. tostring(game.GameId > 0 and game.GameId or game.PlaceId)))
    local cfgDir = cfgRoot .. "/" .. subFolder
    local autoloadMarker = cfgDir .. "/_autoload.txt"

    local function scanConfigs(): { string }
        local names = {}
        if listfilesFn and isfolderFn and isfolderFn(cfgDir) then
            local ok, files = pcall(listfilesFn, cfgDir)
            if ok and type(files) == "table" then
                for _, f in ipairs(files) do
                    local base = string.match(tostring(f), "([^/\\]+)%.json$")
                    if base and base ~= "" then
                        table.insert(names, base)
                    end
                end
            end
        end
        table.sort(names)
        return names
    end

    local function serializeConfig(): { [string]: any }
        local data: { [string]: any } = {}
        for _, key in ipairs(UI._configOrder) do
            local entry = UI._configRegistry[key]
            if entry and entry.Get then
                local ok, val = pcall(entry.Get)
                if ok then
                    data[key] = val
                end
            end
        end
        return data
    end

    local function applyConfigData(data: { [string]: any })
        if type(data) ~= "table" then
            return
        end
        for _, key in ipairs(UI._configOrder) do
            local entry = UI._configRegistry[key]
            if entry and entry.Set and data[key] ~= nil then
                pcall(entry.Set, data[key])
            end
        end
    end

    local cfgSec = settingsTab:Section("CONFIG MANAGER", "Right")
    local nameBox = cfgSec:TextBox({
        Name = "Config Name",
        Default = "default",
        Placeholder = "Enter profile name...",
        SaveIgnore = true,
    })

    local listDrop = cfgSec:Dropdown({
        Name = "Saved Configs",
        Options = scanConfigs(),
        Default = "--",
        SaveIgnore = true,
    })

    local autoloadLbl = cfgSec:Label("Autoload: none")
    local function refreshAutoloadLabel()
        local currentAuto = "none"
        if isfileFn and readfileFn and isfileFn(autoloadMarker) then
            local ok, txt = pcall(readfileFn, autoloadMarker)
            if ok and type(txt) == "string" and txt ~= "" then
                currentAuto = txt
            end
        end
        autoloadLbl:Set("Autoload: " .. currentAuto)
    end
    refreshAutoloadLabel()

    local function refreshDropdown()
        local cfgs = scanConfigs()
        listDrop:SetOptions(cfgs)
        if #cfgs > 0 and listDrop:Get() == "--" then
            listDrop:Set(cfgs[1], true)
        end
    end

    cfgSec:Button({
        Name = "Create / Overwrite Config",
        Callback = function()
            if not writefileFn then
                UI:Notify({ Title = "Config Error", Text = "Executor lacks writefile support", Duration = 3 })
                return
            end
            local cfgName = string.gsub(nameBox:Get(), "[^%w_%-%s]", "")
            if cfgName == "" then
                cfgName = tostring(listDrop:Get())
            end
            if cfgName == "" or cfgName == "--" then
                cfgName = "default"
            end
            ensureFolder(cfgRoot)
            ensureFolder(cfgDir)
            local ok = pcall(writefileFn, cfgDir .. "/" .. cfgName .. ".json", HttpService:JSONEncode(serializeConfig()))
            refreshDropdown()
            listDrop:Set(cfgName, true)
            UI:Notify({ Title = "INKOS Config", Text = ok and ("Saved '" .. cfgName .. "'") or "Save failed", Duration = 2.5 })
        end,
    })

    cfgSec:Button({
        Name = "Load Selected Config",
        Callback = function()
            if not (readfileFn and isfileFn) then
                return
            end
            local sel = tostring(listDrop:Get())
            local path = cfgDir .. "/" .. sel .. ".json"
            if sel == "--" or not isfileFn(path) then
                UI:Notify({ Title = "INKOS Config", Text = "No valid config selected", Duration = 2.5 })
                return
            end
            local ok, decoded = pcall(function()
                return HttpService:JSONDecode(readfileFn(path))
            end)
            if ok and type(decoded) == "table" then
                applyConfigData(decoded)
                UI:Notify({ Title = "INKOS Config", Text = "Loaded '" .. sel .. "'", Duration = 2.5 })
            end
        end,
    })

    cfgSec:Button({
        Name = "Delete Selected Config",
        Callback = function()
            local sel = tostring(listDrop:Get())
            local path = cfgDir .. "/" .. sel .. ".json"
            if delfileFn and isfileFn and isfileFn(path) then
                pcall(delfileFn, path)
                refreshDropdown()
                UI:Notify({ Title = "INKOS Config", Text = "Deleted '" .. sel .. "'", Duration = 2.5 })
            end
        end,
    })

    cfgSec:Button({
        Name = "Set / Clear Autoload",
        Callback = function()
            if not writefileFn then
                return
            end
            local sel = tostring(listDrop:Get())
            if sel == "--" then
                if delfileFn and isfileFn and isfileFn(autoloadMarker) then
                    pcall(delfileFn, autoloadMarker)
                end
            else
                ensureFolder(cfgRoot)
                ensureFolder(cfgDir)
                pcall(writefileFn, autoloadMarker, sel)
            end
            refreshAutoloadLabel()
        end,
    })

    cfgSec:Button({
        Name = "Copy Config JSON",
        Callback = function()
            if setclipboardFn then
                pcall(setclipboardFn, HttpService:JSONEncode(serializeConfig()))
                UI:Notify({ Title = "INKOS Config", Text = "Copied JSON to clipboard", Duration = 2 })
            end
        end,
    })

    -- Apply autoload cleanly if explicitly set by user for this game/folder
    task.defer(function()
        if isfileFn and readfileFn and isfileFn(autoloadMarker) then
            local okAuto, cfgName = pcall(readfileFn, autoloadMarker)
            if okAuto and type(cfgName) == "string" and cfgName ~= "" then
                local path = cfgDir .. "/" .. cfgName .. ".json"
                if isfileFn(path) then
                    local okDec, decoded = pcall(function()
                        return HttpService:JSONDecode(readfileFn(path))
                    end)
                    if okDec and type(decoded) == "table" then
                        applyConfigData(decoded)
                        UI:SetStatus("Autoloaded config: " .. cfgName)
                    end
                end
            end
        end
    end)

    return settingsTab
end

return UI
