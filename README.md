# INKOS UI Library (`inkos-hub-lib`)

Shared UI library for [INKOS Hub](https://github.com/snibzyz/inkos-hub), themed in Obsidian Charcoal / Grey / White / INKREALM Tangerine Orange (`#FA680B`) with native `Sarabun` typography.

## Usage

```lua
local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/snibzyz/inkos-hub-lib/main/prism.lua"))()
UI:SetTitle("INKOS | Game Name")
local tab = UI:Tab("Main")
local sec = tab:Section("Automation")
sec:Toggle({ Name = "Auto Farm", Default = true, Callback = function(v) end })
UI:AddSettingsTab()
UI:Toggle(true)
```

## Assets
- `prism.lua` — Complete standalone UI library (`INKOSPrism`, `RightAlt` toggle, floating logo sticky button, Sarabun font, Search, Config Manager, ColorPicker, Multi-Dropdown, inline Keybind toggles).
- `inkos-mark-white.png` — Official clean white INKOS Squid emblem (used in header & floating sticky button).
