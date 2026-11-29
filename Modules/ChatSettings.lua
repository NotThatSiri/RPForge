-- RP Forge: Settings > Chat (the RP chat window, the typing indicator, the button on the game's chat,
-- names and mentions, and clearing the logs). Two columns: the chat on the left, names and logs on the right.
local _, RPF = ...
local UI = RPF.UI

local function ChatModule() return RPF.GetModule("RPChat") end
local LEFT = 440    -- width of the left column
local RIGHT_X = 470 -- where the right column starts

UI.RegisterSettingsPage({
    key = "chat",
    title = "Chat",
    order = 15,
    build = function(page)
        local layoutLabel = UI.Text(page, "RP CHAT LAYOUT", 10, "muted")
        layoutLabel:SetPoint("TOPLEFT", 0, -4)
        page.chatStyle = UI.Segmented(page, { { "game", "Game style" }, { "story", "Story style" } }, 130, function(value)
            RPF.db.settings.chatStyle = value
            if RPF.RPChat then RPF.RPChat.Refresh() end
        end)
        page.chatStyle:SetPoint("TOPLEFT", layoutLabel, "BOTTOMLEFT", 0, -8)
        local layoutHint = UI.Text(page, 'Game: Kiri says: Well met.     Story: Kiri: "Well met."', 11, "muted")
        layoutHint:SetPoint("TOPLEFT", page.chatStyle, "BOTTOMLEFT", 0, -7)

        local typing = UI.Toggle(page, "Typing indicator",
            "Shows \"Kiri is typing...\" when RP Forge users near you or in your group write, and lets them see "
                .. "when you do (never in whispers).",
            function() return RPF.db.settings.typingIndicator ~= false end,
            function(on) RPF.db.settings.typingIndicator = on end)
        typing:SetPoint("TOPLEFT", layoutHint, "BOTTOMLEFT", 0, -16)
        typing:SetPoint("RIGHT", page, "LEFT", LEFT, 0)

        local group = UI.Toggle(page, "Party and raid in RP chat",
            "The RP chat also shows what your party and raid write, and /p and /ra write to them.",
            function() return RPF.db.settings.chatGroup == true end,
            function(on)
                RPF.db.settings.chatGroup = on
                local chat = ChatModule()
                if chat and chat.UpdateMode then chat.UpdateMode() end
            end)
        group:SetPoint("TOPLEFT", typing, "BOTTOMLEFT", 0, -16)
        group:SetPoint("RIGHT", page, "LEFT", LEFT, 0)

        local whispers = UI.Toggle(page, "Whispers window",
            "Whispers go to their own window, a tab per person. /w Name and /r open it; new ones put a dot on "
                .. "the RP button.",
            function() return RPF.db.settings.chatWhispers == true end,
            function(on)
                RPF.db.settings.chatWhispers = on
                local chat = ChatModule()
                if chat and chat.UpdateMode then chat.UpdateMode() end
            end)
        whispers:SetPoint("TOPLEFT", group, "BOTTOMLEFT", 0, -16)
        whispers:SetPoint("RIGHT", page, "LEFT", LEFT, 0)

        local button = UI.Toggle(page, "RP button on the chat",
            "A small \"RP\" button above the General chat tab that opens and closes the RP chat.",
            function() return RPF.db.settings.chatButton ~= false end,
            function(on)
                RPF.db.settings.chatButton = on
                local chat = ChatModule()
                if chat and chat.UpdateChatButton then chat.UpdateChatButton() end
            end)
        button:SetPoint("TOPLEFT", whispers, "BOTTOMLEFT", 0, -16)
        button:SetPoint("RIGHT", page, "LEFT", LEFT, 0)

        local commandsLabel = UI.Text(page, "COMMANDS IN THE RP CHAT BOX", 10, "muted")
        commandsLabel:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -26)
        local commands = UI.Text(page,
            "/s say    /e emote    /y yell    /kneel, /wave Name and the other game emotes\n"
                .. "/p party    /ra raid    (with party and raid on)\n"
                .. "/w Name whisper    /r answer the last whisper    (with the Whispers window on)\n"
                .. "After /w, names you know show up as you type: Up and Down pick, Tab or Enter takes one. For a "
                .. "name it doesn't know, type the whole name (first and last) and press Enter.\n"
                .. "(OOC), ((OOC)) and lines that start with OOC are dimmed, and your accent leaves them alone.\n"
                .. "Right-click a message for more: copy it, see only that person's messages, whisper them or open "
                .. "their profile. /rpf log opens the chat log.", 11, "text")
        commands:SetPoint("TOPLEFT", commandsLabel, "BOTTOMLEFT", 0, -6)
        commands:SetPoint("RIGHT", page, "LEFT", LEFT, 0)
        commands:SetJustifyH("LEFT")
        commands:SetSpacing(4)

        -- Right column: names and mentions. It's narrow (about 264 wide), so everything stacks.
        local M = RPF.Mentions
        local mentionsLabel = UI.Text(page, "NAMES AND MENTIONS", 10, "muted")
        mentionsLabel:SetPoint("TOPLEFT", RIGHT_X, -4)
        local highlight = UI.Toggle(page, "Highlight names",
            "Names show in their colour; yours stand out, and messages that mention you are marked.",
            function() return M.HighlightOn() end,
            function(on)
                RPF.db.settings.chatHighlight = on
                RPF.Send("MENTIONS_CHANGED")
            end)
        highlight:SetPoint("TOPLEFT", mentionsLabel, "BOTTOMLEFT", 0, -10)
        highlight:SetPoint("RIGHT", page, "RIGHT", 0, 0)
        local sound = UI.Toggle(page, "Sound when you're mentioned",
            "While the RP chat is closed, the RP button gets a dot too.",
            function() return M.SoundOn() end,
            function(on) RPF.db.settings.mentionSoundOn = on end)
        sound:SetPoint("TOPLEFT", highlight, "BOTTOMLEFT", 0, -14)
        sound:SetPoint("RIGHT", page, "RIGHT", 0, 0)

        -- Which sound: a button with a menu (picking one plays it).
        local function SoundLabel(key)
            for _, choice in ipairs(M.SOUNDS) do if choice.key == key then return choice.label end end
            return key
        end
        page.sound = UI.Button(page, "", 160, 24)
        page.sound:SetPoint("TOPLEFT", sound, "BOTTOMLEFT", 28, -6)
        page.sound.label:ClearAllPoints()
        page.sound.label:SetPoint("LEFT", 8, 0)
        page.sound.label:SetPoint("RIGHT", -20, 0)
        page.sound.label:SetJustifyH("LEFT")
        local arrow = UI.Text(page.sound, "v", 10, "muted", "CENTER")
        arrow:SetPoint("RIGHT", -8, 0)
        function page.sound:SetValue(key)
            self.value = key
            self.label:SetText("Sound: " .. SoundLabel(key))
        end
        page.sound:SetScript("OnClick", function(self)
            local items = {}
            for _, choice in ipairs(M.SOUNDS) do
                local key = choice.key
                items[#items + 1] = { choice.label, function()
                    RPF.db.settings.mentionSound = key
                    self:SetValue(key)
                    M.PlaySound(key, true)
                end, checked = self.value == key }
            end
            UI.ShowMenu(self, items)
        end)
        local play = UI.Button(page, "Play", 60, 24)
        play:SetPoint("LEFT", page.sound, "RIGHT", 6, 0)
        play:SetScript("OnClick", function() M.PlaySound(page.sound.value, true) end)

        local namesLabel = UI.Text(page, "YOUR NAMES (THIS CHARACTER)", 10, "muted")
        namesLabel:SetPoint("TOPLEFT", page.sound, "BOTTOMLEFT", -28, -22)
        page.namesKind = UI.Text(page, "", 10, "muted")
        page.namesKind:SetPoint("LEFT", namesLabel, "RIGHT", 8, 0)
        page.names = UI.EditBox(page, 200, 24, function(text)
            M.SetNames(text)
            if page.UpdateNames then page.UpdateNames() end
        end)
        page.names:SetPoint("TOPLEFT", namesLabel, "BOTTOMLEFT", 0, -8)
        page.names:SetPoint("RIGHT", page, "RIGHT", 0, 0)
        page.names:SetMaxLetters(200)
        local reset = UI.Button(page, "Automatic", 90, 22)
        reset:SetPoint("TOPLEFT", page.names, "BOTTOMLEFT", 0, -6)
        reset:SetScript("OnClick", function()
            M.SetNames(nil)
            page.UpdateNames()
        end)
        reset:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("Go back to the automatic list: your first name, your roleplay name and "
                .. "nicknames, kept up to date with your profile.", 0.9, 0.9, 0.9, true)
            GameTooltip:Show()
        end)
        reset:HookScript("OnLeave", function() GameTooltip:Hide() end)
        local namesHint = UI.Text(page, "Separate with commas.", 10, "muted")
        namesHint:SetPoint("LEFT", reset, "RIGHT", 10, 0)
        function page.UpdateNames()
            page.names:SetText(M.NamesText())
            page.names:SetCursorPosition(0)
            page.namesKind:SetText(M.IsAutomatic() and "automatic" or "your own")
        end

        -- Clearing asks once more in a small menu, so it can't happen by accident.
        local logsLabel = UI.Text(page, "LOGS", 10, "muted")
        logsLabel:SetPoint("TOPLEFT", reset, "BOTTOMLEFT", 0, -22)
        local clearChat = UI.Button(page, "Clear RP chat", 127, 26)
        clearChat:SetPoint("TOPLEFT", logsLabel, "BOTTOMLEFT", 0, -8)
        clearChat:SetScript("OnClick", function(self)
            UI.ShowMenu(self, { { "Yes, clear the RP chat log", function()
                local chat = ChatModule()
                if chat then chat.ClearLog() end
            end } })
        end)
        local clearWhispers = UI.Button(page, "Clear whispers", 127, 26)
        clearWhispers:SetPoint("LEFT", clearChat, "RIGHT", 10, 0)
        clearWhispers:SetScript("OnClick", function(self)
            UI.ShowMenu(self, { { "Yes, clear all whispers", function()
                if RPF.Whispers then RPF.Whispers.ClearAll() end
            end } })
        end)
        local openLog = UI.Button(page, "Open the chat log", 264, 26)
        openLog:SetPoint("TOPLEFT", clearChat, "BOTTOMLEFT", 0, -8)
        openLog:SetScript("OnClick", function() if RPF.ChatLog then RPF.ChatLog.Open() end end)
        local logsHint = UI.Text(page, "Or /rpf clearchat. A whisper tab can be cleared on its own (right-click "
            .. "it). The chat log shows one person's messages, or a few people's, and can search.", 10, "muted")
        logsHint:SetPoint("TOPLEFT", openLog, "BOTTOMLEFT", 0, -8)
        logsHint:SetPoint("RIGHT", page, "RIGHT", 0, 0)
        logsHint:SetJustifyH("LEFT")
    end,
    onShow = function(page)
        page.chatStyle:SetValue(RPF.db.settings.chatStyle == "story" and "story" or "game")
        page.sound:SetValue(RPF.Mentions.SoundKey())
        page.UpdateNames()
    end,
})
