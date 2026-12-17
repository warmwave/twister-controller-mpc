-- MIDI Fighter Twister controller for MPC
-- Normal (ch0): Q-Links 0-15
-- Shift (ch4): Send 1-4 for tracks 0-3

-- Configuration
local CONFIG = {
    DEBUG = true,           -- Enable debug logging
    QLINK = {
        CHANNEL = 0,        -- MIDI channel for Q-Links
        CC = {0, 15}        -- CC range [start, end]
    },
    SEND = {
        CHANNEL = 4,        -- MIDI channel for Sends
        CC = {0, 15}        -- CC range [start, end]
    },
    NUM_TRACKS = 4,         -- Number of tracks
    NUM_SENDS = 4,          -- Number of sends per track
    TIMER_INTERVAL = 100,   -- LED update interval (ms)
    LED_MODE = 127          -- LED mode: 127 = multi-point (dots), 0 = single (color)
}

local prev_led_values = {}
for i = 0, 15 do
    prev_led_values[i] = -1
end

local timer_count = 0
local shift_active = false
local current_screen = "unknown"

local function debug_log(msg)
    if CONFIG.DEBUG then
        print(msg)
    end
end

local function twister_to_qlink(encoder_idx)
    if current_screen == "Track Mixer" then
        -- Track Mixer: нижний ряд (кнобы 13-16 = idx 12-15) → Q-Links 0-3 (Volume, Pan, Mute, Solo)
        -- третий ряд (кнобы 9-12 = idx 8-11) → Q-Links 4-7 (Send 1-4)
        if encoder_idx >= 12 then
            return encoder_idx - 12  -- 12→0, 13→1, 14→2, 15→3
        elseif encoder_idx >= 8 then
            return encoder_idx - 4   -- 8→4, 9→5, 10→6, 11→7
        else
            return -1  -- не маппится
        end
    else
        -- Main Mode и другие: все 16 кнобов, row-major снизу вверх
        local row = math.floor(encoder_idx / 4)
        local col = encoder_idx % 4
        local inverted_row = 3 - row
        return inverted_row * 4 + col
    end
end

local function register_qlink_mapping()
    -- Remove old mappings
    for cc = CONFIG.QLINK.CC[1], CONFIG.QLINK.CC[2] do
        twister.mappings.controlSurface.qlinks.RemoveAbsoluteCCToQLink(CONFIG.QLINK.CHANNEL, cc)
    end
    
    -- Register new mappings based on current screen
    for cc = CONFIG.QLINK.CC[1], CONFIG.QLINK.CC[2] do
        local qlink_idx = twister_to_qlink(cc - CONFIG.QLINK.CC[1])
        if qlink_idx >= 0 then
            twister.mappings.controlSurface.qlinks.AddAbsoluteCCToQLink(CONFIG.QLINK.CHANNEL, cc, qlink_idx)
        end
    end
end

local function force_led_update()
    -- Reset all LED values to force immediate update
    for i = 0, 15 do
        prev_led_values[i] = -1
    end
end

local function set_led_ring_mode(encoder, mode)
    -- CC 80-95 на канале 1 (MIDI channel 2) устанавливает режим LED ring
    -- mode: 127 = multi-point (dots), 0 = single (color)
    local cc = 80 + encoder
    local value = mode
    twister.midiOut.SendMIDICC(1, cc, value, 0)
    debug_log("Set LED ring mode for encoder " .. encoder .. " to " .. (mode == 127 and "multi" or "single"))
end

local function on_screen_change(mode)
    current_screen = mode
    debug_log("Screen changed to: " .. mode)
    
    -- Re-register Q-Link mapping for new screen
    register_qlink_mapping()
    
    -- Re-set LED ring mode on screen change
    for i = 0, 15 do
        set_led_ring_mode(i, CONFIG.LED_MODE)
    end
    
    -- Reset LED values to force update on screen change
    force_led_update()
end

local function get_send_value(track_idx, send_idx)
    -- send_idx: 1-4
    local track = mpc.tracks.normalTracks[track_idx]
    if not track then return 0 end
    
    local send_name = "Send" .. send_idx
    local send = track[send_name]
    if not send then return 0 end
    
    local value = send.value
    if value == nil then return 0 end
    
    -- value может быть 0.0-1.0 или 0-127
    if value <= 1.0 then
        return math.floor(value * 127)
    else
        return math.floor(value)
    end
end

local function set_send_value(track_idx, send_idx, value)
    local track = mpc.tracks.normalTracks[track_idx]
    if not track then return end
    
    local send_name = "Send" .. send_idx
    local send = track[send_name]
    if not send then return end
    
    -- value 0-127 → 0.0-1.0
    send.value = value / 127
end

local function send_led_feedback()
    timer_count = timer_count + 1
    
    -- Poll screen mode every 10 ticks (1 second)
    if timer_count % 10 == 0 then
        local mode = mpc.engineMode.CurrentMode.value
        if mode ~= current_screen then
            current_screen = mode
            debug_log("Screen changed to: " .. mode)
        end
        debug_log("Timer tick " .. timer_count .. " (shift=" .. tostring(shift_active) .. ", screen=" .. current_screen .. ")")
    end
    
    for i = 0, 15 do
        local led_value = 0
        
        if not shift_active then
            -- Normal mode: Q-Links 0-15
            local qlink_idx = twister_to_qlink(i)
            if qlink_idx >= 0 then
                local pos = mpc.controlSurface.qlinks[qlink_idx].GetPosition()
                led_value = math.floor(pos)
            else
                -- Кноб не маппится на этом экране
                led_value = 0
            end
        else
            -- Shift mode: Send 1-4 for tracks 0-3 (столбцы = треки)
            local track_idx = math.floor(i / CONFIG.NUM_TRACKS)
            local send_idx = (i % CONFIG.NUM_TRACKS) + 1
            led_value = get_send_value(track_idx, send_idx)
        end
        
        if led_value < 0 then led_value = 0 end
        if led_value > 127 then led_value = 127 end
        
        if prev_led_values[i] ~= led_value then
            debug_log("LED " .. i .. ": " .. led_value .. " (shift=" .. tostring(shift_active) .. ")")
            twister.midiOut.SendMIDICC(0, i, led_value, 0)
            prev_led_values[i] = led_value
        end
    end
end

function twister.HandleMIDICC(channel, cc, value)
    debug_log("MIDI: ch=" .. channel .. " cc=" .. cc .. " val=" .. value)
    
    -- Normal mode: QLINK channel and CC range
    if channel == CONFIG.QLINK.CHANNEL and cc >= CONFIG.QLINK.CC[1] and cc <= CONFIG.QLINK.CC[2] then
        shift_active = false
        local qlink_idx = twister_to_qlink(cc - CONFIG.QLINK.CC[1])
        if qlink_idx >= 0 then
            if value == 127 then
                mpc.controlSurface.qlinks[qlink_idx].Touch(1)
            else
                mpc.controlSurface.qlinks[qlink_idx].Touch(0)
            end
        end
        return
    end
    
    -- Shift mode: SEND channel and CC range
    if channel == CONFIG.SEND.CHANNEL and cc >= CONFIG.SEND.CC[1] and cc <= CONFIG.SEND.CC[2] then
        shift_active = true
        local cc_offset = cc - CONFIG.SEND.CC[1]
        local track_idx = cc_offset % CONFIG.NUM_TRACKS
        local send_idx = math.floor(cc_offset / CONFIG.NUM_TRACKS) + 1
        
        -- Устанавливаем значение Send
        set_send_value(track_idx, send_idx, value)
        debug_log("Set track " .. track_idx .. " send " .. send_idx .. " = " .. value)
        return
    end
end

function twister.HandleTimer()
    send_led_feedback()
end

function twister.OnLoad()
    debug_log("Twister OnLoad start")
    
    -- Listen to screen changes
    mpc.engineMode.CurrentMode:listen(on_screen_change, "Twister")
    debug_log("Listening to screen changes")
    
    -- Устанавливаем режим LED для всех энкодеров
    for i = 0, 15 do
        set_led_ring_mode(i, CONFIG.LED_MODE)
    end
    
    -- Register Q-Link mapping (will be re-registered on screen change)
    register_qlink_mapping()
    
    -- Регистрируем CC для скрипта (оба канала)
    for cc = CONFIG.QLINK.CC[1], CONFIG.QLINK.CC[2] do
        twister.mappings.script.AddCCToScript(CONFIG.QLINK.CHANNEL, cc)
    end
    for cc = CONFIG.SEND.CC[1], CONFIG.SEND.CC[2] do
        twister.mappings.script.AddCCToScript(CONFIG.SEND.CHANNEL, cc)
    end
    
    debug_log("Starting timer...")
    twister.timer.Start(CONFIG.TIMER_INTERVAL)
    debug_log("Twister controller loaded, timer started")
end

function twister.OnUnload()
    twister.timer.Stop()
end
