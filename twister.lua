-- MIDI Fighter Twister controller for MPC

local prev_led_values = {}
for i = 0, 15 do
    prev_led_values[i] = -1
end

local timer_count = 0

local function twister_to_qlink(encoder_idx)
    local row = math.floor(encoder_idx / 4)
    local col = encoder_idx % 4
    return col * 4 + row
end

local function set_led_ring_mode(encoder, mode)
    -- CC 80-95 на канале 1 (MIDI channel 2) устанавливает режим LED ring
    -- mode: 0 = Single LED (цвет), 1 = Multi LED (точки)
    -- Значение 0-63 = single, 64-127 = multi
    local cc = 80 + encoder
    local value = mode == 1 and 127 or 0
    twister.midiOut.SendMIDICC(0, cc, value, 0)
    print("Set LED ring mode for encoder " .. encoder .. " to " .. (mode == 1 and "multi" or "single"))
end

local function send_led_feedback()
    timer_count = timer_count + 1
    if timer_count % 10 == 0 then
        print("Timer tick " .. timer_count)
    end
    
    for i = 0, 15 do
        local qlink_idx = twister_to_qlink(i)
        local pos = mpc.controlSurface.qlinks[qlink_idx].GetPosition()
        
        local led_value = math.floor(pos)
        if led_value < 0 then led_value = 0 end
        if led_value > 127 then led_value = 127 end
        
        if prev_led_values[i] ~= led_value then
            print("LED " .. i .. ": " .. led_value)
            twister.midiOut.SendMIDICC(0, i, led_value, 0)
            prev_led_values[i] = led_value
        end
    end
end

function twister.HandleMIDICC(channel, cc, value)
    print("MIDI: ch=" .. channel .. " cc=" .. cc .. " val=" .. value)
    
    if channel == 0 and cc >= 0 and cc <= 15 then
        local qlink_idx = twister_to_qlink(cc)
        if value == 127 then
            mpc.controlSurface.qlinks[qlink_idx].Touch(1)
        else
            mpc.controlSurface.qlinks[qlink_idx].Touch(0)
        end
    end
end

function twister.HandleTimer()
    send_led_feedback()
end

function twister.OnLoad()
    print("Twister OnLoad start")
    
    -- Устанавливаем режим Multi LED (точки) для всех энкодеров
    for i = 0, 15 do
        set_led_ring_mode(i, 1)
    end
    
    for i = 0, 15 do
        local qlink_idx = twister_to_qlink(i)
        twister.mappings.controlSurface.qlinks.AddAbsoluteCCToQLink(0, i, qlink_idx)
    end
    
    for i = 0, 15 do
        twister.mappings.script.AddCCToScript(0, i)
    end
    
    print("Starting timer...")
    twister.timer.Start(100)
    print("Twister controller loaded, timer started")
end

function twister.OnUnload()
    twister.timer.Stop()
end
