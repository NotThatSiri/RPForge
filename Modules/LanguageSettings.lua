-- RP Forge: Settings > IC languages. How languages work for you, on every character: the switch for the whole
-- system, the chats you speak your language in, learning by hearing, tag colours and full immersion. Which
-- languages you know (and how well) is on each profile's Languages tab.
local _, RPF = ...
local UI = RPF.UI

local function ChatTicks(page, anchor, channels, get, set)
    local last, first
    for i, spec in ipairs(channels) do
        local mode, name = spec[1], spec[2]
        local toggle = UI.Toggle(page, name, nil, function() return get(mode) end, function(on) set(mode, on) end)
        toggle:SetWidth(104)
        if i == 1 then
            toggle:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -6)
            first = toggle
        else
            toggle:SetPoint("LEFT", last, "RIGHT", 4, 0)
        end
        last = toggle
        page.toggles[#page.toggles + 1] = toggle
    end
    return first
end

UI.RegisterSettingsPage({
    key = "languages",
    title = "IC languages",
    order = 17,
    build = function(page)
        local L = RPF.Languages
        if not L then return end
        page.toggles = {}
        local function Add(toggle)
            page.toggles[#page.toggles + 1] = toggle
            toggle:SetPoint("RIGHT", page, "RIGHT", 0, 0)
            return toggle
        end

        local on = Add(UI.Toggle(page, "Languages on",
            "While In Character, you speak your language and read the languages you know. Off: everything stays "
                .. "as written. Also in the menu above the RP chat box.",
            function() return L.Enabled() end, function(v) L.SetEnabled(v) end))
        on:SetPoint("TOPLEFT", 0, -4)

        page.offNote = UI.Text(page, "", 11, "accent")
        page.offNote:SetPoint("TOPLEFT", on, "BOTTOMLEFT", 28, -2)
        local whereLabel = UI.Text(page, "SPEAK YOUR LANGUAGE IN", 10, "muted")
        whereLabel:SetPoint("TOPLEFT", on, "BOTTOMLEFT", 0, -22)
        local where = ChatTicks(page, whereLabel, L.CHANNELS, L.SpeaksIn, L.SetSpeaksIn)

        local gameChat = Add(UI.Toggle(page, "Also in the game's chat box",
            "What you type in the game's own chat box is spoken in your language too, not just the RP chat box.",
            function() return RPF.db.settings.languagesGameChat ~= false end,
            function(v) RPF.db.settings.languagesGameChat = v and true or false end))
        gameChat:SetPoint("TOPLEFT", where, "BOTTOMLEFT", 0, -14)

        local hearing = Add(UI.Toggle(page, "Learn by hearing",
            "Every word you hear in a language teaches you a little, at most 3% a day for each language. Lessons "
                .. "count either way.",
            function() return L.LearnsByHearing() end, function(v) L.SetLearnsByHearing(v) end))
        hearing:SetPoint("TOPLEFT", gameChat, "BOTTOMLEFT", 0, -12)

        local colours = Add(UI.Toggle(page, "Colour [Language] tags in chat",
            "Each language's tag in its own colour. Change a colour with the square next to the language on your "
                .. "profile's Languages tab.",
            function() return RPF.db.settings.languageColours ~= false end,
            function(v)
                RPF.db.settings.languageColours = v and true or false
                RPF.Send("LANGUAGES_CHANGED")
            end))
        colours:SetPoint("TOPLEFT", hearing, "BOTTOMLEFT", 0, -12)

        local immersion = Add(UI.Toggle(page, "Full immersion",
            "What others say in a language you don't fully know is scrambled, Common too, in the chats ticked "
                .. "below. *Actions* and (OOC) stay readable.",
            function() return L.ImmersionChosen() end, function(v) L.SetImmersion(v) end))
        immersion:SetPoint("TOPLEFT", colours, "BOTTOMLEFT", 0, -12)
        local scrambleLabel = UI.Text(page, "SCRAMBLE IN", 10, "muted")
        scrambleLabel:SetPoint("TOPLEFT", immersion, "BOTTOMLEFT", 0, -14)
        local scramble = ChatTicks(page, scrambleLabel, L.IMMERSION_CHANNELS, L.ImmersesIn, L.SetImmersesIn)

        local open = UI.Button(page, "Your languages...", 170, 26)
        open:SetPoint("TOPLEFT", scramble, "BOTTOMLEFT", 0, -22)
        open:SetScript("OnClick", function() UI.OpenProfile("languages") end)
        local openHint = UI.Text(page, "Which languages you know, and how well: on each profile.", 11, "muted")
        openHint:SetPoint("LEFT", open, "RIGHT", 14, 0)

        function page.RefreshAll()
            for _, t in ipairs(page.toggles) do t:Refresh() end
            page.offNote:SetText(L.Enabled() and "" or "Languages are off, so nothing below does anything until you turn them on.")
        end
        RPF.Listen("LANGUAGES_CHANGED", function() if page:IsVisible() then page.RefreshAll() end end)
    end,
    onShow = function(page)
        if page.RefreshAll then page.RefreshAll() end
    end,
})
