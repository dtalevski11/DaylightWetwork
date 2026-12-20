-- Wetwork - Options
-- Cards in Wetwork's own section of the Daylight UI options window, plus the
-- slash commands. Kept in small cards rather than one tall one.

local ADDON, ns = ...
if not ns.API then return end

local me, API = ns.me, ns.API
local D = ns.DEFAULTS

---------------------------------------------------------------------------
-- The bar
---------------------------------------------------------------------------
me.AddOptionsGroup("Wetwork.main", {
    label = "Buttons",
    items = {
        { type = "slider", key = "size", label = "Button size",
          desc = "How big the four buttons are.",
          min = 20, max = 64, step = 1, unit = "px", default = D.size },

        { type = "slider", key = "spacing", label = "Gap inside a hand",
          desc = "Between the stone and the poison of the same weapon.",
          min = 0, max = 20, step = 1, unit = "px", default = D.spacing },

        { type = "slider", key = "handGap", label = "Split between hands",
          desc = "The space the middle button sits in, between the two hands. Everything else keeps its own gap.",
          min = 0, max = 60, step = 2, unit = "px", default = D.handGap },

        { type = "toggle", key = "swapHands", label = "Off hand on the left",
          desc = "Flips which pair sits on which side.",
          default = D.swapHands },

        { type = "text", label = "The four coating buttons and the middle button are fixed. The tea and the lockpick are yours to switch off, and the row stays balanced either way." },

        { type = "toggle", key = "teaButton", label = "Thistle Tea",
          desc = "A Thistle Tea button at the left end of the bar.",
          default = ns.DEFAULTS.teaButton },

        { type = "toggle", key = "pickButton", label = "Pick lock",
          desc = "Sits at the right end of the bar, answering the tea.",
          default = ns.DEFAULTS.pickButton },

            },
})

---------------------------------------------------------------------------
-- The close-range warning
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- What the buttons show
---------------------------------------------------------------------------
me.AddOptionsGroup("Wetwork.main", {
    label = "Readouts",
    items = {
        { type = "toggle", key = "timerBar", label = "Time left",
          desc = "The countdown under each button. It appears only once something is on the weapon.",
          default = D.timerBar },

        { type = "toggle", key = "charges", label = "Charges",
          desc = "The charges left, bottom right of the icon. Poisons only; stones have none.",
          default = D.charges,
          disabled = function(get) return not get("timerBar") end },

        { type = "slider", key = "lowAt", label = "Warn under seconds",
          desc = "The countdown turns red, and the icon starts pulsing, with this long left.",
          min = 60, max = 900, step = 30, default = D.lowAt },

        { type = "slider", key = "lowCharges", label = "Warn under charges",
          desc = "Charges left before a poison counts as low. Poisons only; 0 turns it off.",
          min = 0, max = 100, step = 5, default = D.lowCharges },

        { type = "toggle", key = "flashLow", label = "Flash when low",
          desc = "Pulses the icon while a coating is low on time or charges.",
          default = D.flashLow },

        { type = "toggle", key = "fadeBare", label = "Fade when bare",
          desc = "Fades a button whenever that weapon is carrying nothing, so a bright button always means a coated weapon.",
          default = D.fadeBare },

        { type = "toggle", key = "everyRank", label = "Every poison rank",
          desc = "Off: the picker offers the best rank of each family you carry. Stones always show every grade.",
          default = D.everyRank },
    },
})

---------------------------------------------------------------------------
-- The close-range warning
---------------------------------------------------------------------------
me.AddOptionsGroup("Wetwork.main", {
    label = "Close-range warning",
    items = {
        { type = "toggle", key = "pullWarn", label = "Check my weapons on a pull",
          desc = "A word when a fight opens on a weapon that is bare, nearly out of time, or nearly out of charges. It uses the two warning thresholds above, and says nothing about a coating you could not replace anyway.",
          default = D.pullWarn },

        { type = "dropdown", key = "pullWarnWhere", label = "Check",
          values = { always = "Wherever I am", instances = "Only in instances" },
          desc = "Out in the world most fights are not worth a word.",
          default = D.pullWarnWhere,
          disabled = function(get) return not get("pullWarn") end },

        { type = "toggle", key = "pullWarnSound", label = "With a sound",
          desc = "A tone alongside the message.",
          default = D.pullWarnSound,
          disabled = function(get) return not get("pullWarn") end },

        { type = "toggle", key = "gauge", label = "Threat line",
          desc = "A line above the bar that grows from the middle outwards as something closes on you, green to yellow to red. Full red once something has pulled.",
          default = D.gauge },

        { type = "toggle", key = "gaugeAlways", label = "Keep the line on screen",
          desc = "Off: it appears only when something is near enough to matter.",
          default = D.gaugeAlways,
          disabled = function(get) return not get("gauge") end },

        { type = "slider", key = "gaugeH", label = "Line thickness",
          desc = "How thick the threat line is.",
          min = 2, max = 30, step = 1, unit = "px", default = D.gaugeH,
          disabled = function(get) return not get("gauge") end },

        { type = "slider", key = "gaugeY", label = "Line height",
          desc = "Where the line sits, measured from the top edge of the buttons. Up is positive; go negative and it drops onto the buttons, and far enough to run straight through the middle of them.",
          min = -120, max = 120, step = 1, unit = "px", default = D.gaugeY,
          disabled = function(get) return not get("gauge") end },

        { type = "toggle", key = "proximity", label = "Warn me with a sound",
          desc = "A tone as you close on something that can pull. It speaks on the way in only, not while you hold your ground. Works with or without the line.",
          default = D.proximity },

        { type = "toggle", key = "proxWhenVisible", label = "Warn when not stealthed",
          desc = "The warning while stealth is down, at the full pull range.",
          default = D.proxWhenVisible,
          disabled = function(get) return not get("proximity") end },

        { type = "toggle", key = "proxWhenStealthed", label = "Warn while stealthed",
          desc = "The warning while you are stealthed, at the much shorter range below.",
          default = D.proxWhenStealthed,
          disabled = function(get) return not get("proximity") end },

        { type = "toggle", key = "proxOnlyOOC", label = "Out of combat only",
          desc = "Silent once you are already fighting.",
          default = D.proxOnlyOOC,
          disabled = function(get) return not get("proximity") end },

        { type = "dropdown", key = "proxSound", label = "Sound",
          desc = "Which tone it uses. Picking one plays it.",
          values = {
              ping    = "Map ping",
              tick    = "Soft tick",
              warn    = "Raid warning",
              ready   = "Ready check",
              page    = "Page turn",
              alarm   = "Alarm clock",
          },
          default = D.proxSound,
          disabled = function(get) return not get("proximity") end },

        { type = "slider", key = "proxStealthRange", label = "Stealthed pull range",
          desc = "Yards a mob of your own level notices you from while you are stealthed, before its level is counted. Learned separately from the unstealthed range.",
          min = 2, max = 20, step = 1, default = D.proxStealthRange,
          disabled = function(get)
              return not get("proximity") or not get("proxWhenStealthed")
          end },

        { type = "slider", key = "proxBias", label = "Pull range nudge",
          desc = "Yards added to the estimate. Raise it to be warned earlier.",
          min = -10, max = 10, step = 1, default = D.proxBias,
          disabled = function(get) return not get("proximity") end },

        { type = "button", label = "Forget learned pull ranges",
          func = function() ns.ForgetLore() end },
    },
})

---------------------------------------------------------------------------
-- Bits and pieces
---------------------------------------------------------------------------
me.AddOptionsGroup("Wetwork.main", {
    label = "Stock",
    items = {
        { type = "text", label = "What your bags hold, and what those reagents would make." },
        { type = "button", label = "Open the stock window",
          func = function() ns.ToggleStock() end },
    },
})

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local function help()
    print("|cff6ad48fWetwork|r")
    print("  |cffffd100/ww|r          settings")
    print("  |cffffd100/ww stock|r    what is in your bags")
    print("  |cffffd100/ww check|r    are my weapons ready")
    print("  |cffffd100/ww range|r    what the range checks answer right now")
    print("  |cffffd100/ww forget|r   forget every learned pull range")
    print("  |cffffd100/ww scan|r     find coatings the catalog does not know")
    print("  |cffffd100/ww spells|r   which rogue spells were resolved")
    print("  |cffffd100/ww perf|r     what the close-range warning costs")
    print("  |cffffd100/ww sounds|r   play every warning sound in turn")
    print("  |cffffd100/ww bench|r    what the bench button is armed with")
    print("  |cffffd100/ww debug|r    what each button is armed with")
end

local function debugDump()
    print("|cff6ad48fWetwork|r debug")
    for _, b in ipairs(ns.buttons) do
        local id = ns.ItemFor(b.slot)
        print(string.format("  %s -> %s (id %s, bags %d)",
            b.slot.id, id and ns.NameFor(id) or "nothing",
            tostring(id), id and ns.Have(id) or 0))
        local macro = b:GetAttribute("macrotext")
        if macro then
            print("      " .. macro:gsub("\n", "  |  "))
        end
    end
    for _, slot in ipairs({ 16, 17 }) do
        for _, kind in ipairs({ "poison", "stone" }) do
            local c = ns.CoatingOn(slot, kind)
            if c then
                print(string.format("  slot %d %s: %s, %s left, charges %s",
                    slot, kind, tostring(c.name),
                    c.seconds and ns.Clock(c.seconds) or "?",
                    tostring(c.charges)))
            end
        end
    end
end

SLASH_WETWORK1 = "/wetwork"
SLASH_WETWORK2 = "/ww"
SlashCmdList["WETWORK"] = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")

    if msg == "stock" or msg == "bags" then
        ns.ToggleStock()

    elseif msg == "range" then
        ns.RangeReport()

    elseif msg == "forget" then
        ns.ForgetLore()

    elseif msg == "spells" then
        ns.SpellReport()

    elseif msg == "sounds" then
        ns.TestSounds()

    elseif msg == "perf" then
        local n, total, worst = ns.sweepN or 0, ns.sweepMs or 0, ns.sweepWorst or 0
        if n == 0 then
            print("|cff6ad48fWetwork|r: the close-range warning has not run yet.")
        else
            print(string.format(
                "|cff6ad48fWetwork|r: %d sweeps, %.3f ms average, %.3f ms worst.",
                n, total / n, worst))
            print("  It runs 5 times a second, so that average is "
                .. string.format("%.2f%%", (total / n) * 5 / 10)
                .. " of a frame budget at 60 fps.")
        end
        ns.sweepN, ns.sweepMs, ns.sweepWorst = 0, 0, 0

    elseif msg == "check" then
        if ns.CheckCoatings then ns.CheckCoatings() end

    elseif msg == "bench" then
        if ns.BenchReport then ns.BenchReport() end

    elseif msg == "scan" then
        ns.ScanUnknown()

    elseif msg == "debug" then
        debugDump()

    elseif msg == "help" or msg == "?" then
        help()

    else
        ns.OpenSettings()
    end
end
