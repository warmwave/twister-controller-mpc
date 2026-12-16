# Twister Controller for MPC Live III

Lua controller script for MIDI Fighter Twister using the official Custom Controller Scripts API from MPC OS 3.11+. Alternative to LD_PRELOAD addons (mjx-mpc-twister) that break with every MPC OS update.

## Features

### Q-Links (adaptive mapping)

16 Twister encoders map to MPC Q-Links. Mapping adapts to the current MPC screen:

| Screen | Active encoders | Mapping |
|--------|----------------|---------|
| **Main Mode** | 0-15 (all) | Row-major, bottom to top |
| **Track Mixer** | 8-15 (bottom row) | Row-major, bottom to top |

On screens where not all encoders are active (e.g., Track Mixer shows only 8 knobs), inactive encoders on Twister are disabled — LED turns off, rotation is ignored.

### Sends (Shift mode)

Bonus: 16 encoders control **Send 1-4 for tracks 0-3**.

Activated by pressing a Twister knob (Shift Encoder Toggle). After pressing, the knob switches to the 5th MIDI channel and controls Sends:

```
Knob 0  → Track 0, Send 1
Knob 1  → Track 1, Send 1
Knob 2  → Track 2, Send 1
Knob 3  → Track 3, Send 1
Knob 4  → Track 0, Send 2
...
Knob 15 → Track 3, Send 4
```

LED ring on Twister shows the current Send value.

## Installation

### Requirements

- MPC Live III with MPC OS 3.11+
- MIDI Fighter Twister
- SSH access to MPC (Developer mode ON)

### Steps

1. Clone the repository:
```bash
git clone <repo-url>
cd ./twister-controller
```

2. Configure:
```bash
cp .env.example .env
# Edit .env with your settings
```

3. Install:
```bash
./install.sh -i
```

4. Connect Twister via USB to MPC. The script will load automatically.

### Uninstall

```bash
./install.sh -u
```

### Check status

```bash
./install.sh -s
```

## Configuration

### `.env`

Local installer settings:

```bash
MPC_HOST="root@<MPC_IP>"
TARGET_DIR="/nvme/MPC Documents/Devices/Twister"
```

### `twister.lua`

Script configuration at the top of the file:

```lua
local CONFIG = {
    DEBUG = false,          -- Debug logging (true/false)
    QLINK = {
        CHANNEL = 0,        -- MIDI channel for Q-Links
        CC = {0, 15}        -- CC range [start, end]
    },
    SEND = {
        CHANNEL = 4,        -- MIDI channel for Sends
        CC = {0, 15}        -- CC range [start, end]
    },
    NUM_TRACKS = 4,         -- Number of tracks for Sends
    NUM_SENDS = 4,          -- Number of sends per track
    TIMER_INTERVAL = 100,   -- LED update interval (ms)
    LED_MODE = 127          -- LED mode: 127 = dots, 0 = color
}
```

### `twister.ini`

Device configuration for MPC:

```ini
[Device]
name=DJ TechTools
model=Midi Fighter Twister

[IO]
input=Midi Fighter Twister MIDI 1,Midi Fighter Twister MIDI 1
```

## Development

### Adding a new screen

1. Enable `DEBUG = true` in `twister.lua`
2. Switch to the new screen in MPC
3. Check logs: `journalctl -u acvs -f | grep "Screen changed"`
4. Note the screen name (e.g., "Sample Edit")
5. Turn knob 0, see which Q-Link changes on the screen
6. Repeat for all knobs
7. Add mapping to the `twister_to_qlink()` function:

```lua
local function twister_to_qlink(encoder_idx)
    if current_screen == "Sample Edit" then
        -- New mapping
        return ...
    elseif current_screen == "Track Mixer" then
        -- ...
    end
end
```

### Testing

```bash
# Install changes
./install.sh -i

# Watch logs in real-time
ssh root@<MPC_IP> 'journalctl -u acvs -f'
```

## Project structure

```
twister-controller/
├── .env.example     # Configuration template
├── .env             # Local settings (gitignored)
├── .gitignore
├── README.md        # This file
├── twister.lua      # Controller script
├── twister.ini      # Device configuration
└── install.sh       # Installer/uninstaller
```

## How it works

1. MPC loads `twister.ini` from `/nvme/MPC Documents/Devices/Twister/`
2. MPC finds `twister.lua` and calls `OnLoad()`
3. Script registers MIDI CC for both channels (QLINK and SEND)
4. Script listens to screen changes via `mpc.engineMode.CurrentMode:listen()`
5. When turning a Twister knob, it sends CC on the corresponding channel
6. Script receives CC in `HandleMIDICC()`, determines current screen, maps knob to Q-Link
7. Timer polls Q-Links/Sends values every 100ms and updates LED ring on Twister

## Links

- [MIDI Fighter Twister](https://www.midifighter.com/#Twister)
- [MPC Controller Scripts API](https://github.com/open-mpc/mpc-controllers)
- [MPC OS 3.11 Release Notes](https://www.akaipro.com/mpc-release-notes/)

## License

MIT
