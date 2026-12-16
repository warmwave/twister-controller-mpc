# Twister Controller for MPC Live III

Lua controller script для MIDI Fighter Twister, использующий официальный Custom Controller Scripts API из MPC OS 3.11+. Альтернатива LD_PRELOAD аддонам (mjx-mpc-twister), которые ломаются при каждом обновлении MPC OS.

## Возможности

### Q-Links (адаптивный маппинг)

16 энкодеров Twister мапятся на Q-Links MPC. Маппинг адаптируется под текущий экран MPC:

| Экран | Активные кнобы | Маппинг |
|-------|----------------|---------|
| **Main Mode** | 0-15 (все) | Row-major, снизу вверх |
| **Track Mixer** | 8-15 (нижний ряд) | Row-major, снизу вверх |

На экранах, где не все кнобы активны (например, Track Mixer показывает только 8 ручек), неактивные кнобы на Twister отключаются — LED гаснет, поворот игнорируется.

### Sends (Shift-режим)

Бонус: 16 энкодеров управляют **Send 1-4 для треков 0-3**.

Активируется нажатием на кноб Twister (Shift Encoder Toggle). После нажатия кноб переключается на 5й MIDI канал и управляет Sends:

```
Кноб 0  → Track 0, Send 1
Кноб 1  → Track 1, Send 1
Кноб 2  → Track 2, Send 1
Кноб 3  → Track 3, Send 1
Кноб 4  → Track 0, Send 2
...
Кноб 15 → Track 3, Send 4
```

LED ring на Twister показывает текущее значение Send.

## Установка

### Требования

- MPC Live III с MPC OS 3.11+
- MIDI Fighter Twister
- SSH доступ к MPC (Developer mode ON)

### Шаги

1. Клонировать репозиторий:
```bash
git clone <repo-url>
cd ./twister-controller
```

2. Настроить конфигурацию:
```bash
cp .env.example .env
# Отредактировать .env под свои настройки
```

3. Установить:
```bash
./install.sh -i
```

4. Подключить Twister по USB к MPC. Скрипт загрузится автоматически.

### Удаление

```bash
./install.sh -u
```

### Проверка статуса

```bash
./install.sh -s
```

## Конфигурация

### `.env`

Локальные настройки установщика:

```bash
MPC_HOST="root@192.168.1.116"
TARGET_DIR="/nvme/MPC Documents/Devices/Twister"
```

### `twister.lua`

Конфигурация скрипта в начале файла:

```lua
local CONFIG = {
    DEBUG = false,          -- Debug logging (true/false)
    QLINK = {
        CHANNEL = 0,        -- MIDI channel для Q-Links
        CC = {0, 15}        -- CC range [start, end]
    },
    SEND = {
        CHANNEL = 4,        -- MIDI channel для Sends
        CC = {0, 15}        -- CC range [start, end]
    },
    NUM_TRACKS = 4,         -- Количество треков для Sends
    NUM_SENDS = 4,          -- Количество сендов на трек
    TIMER_INTERVAL = 100,   -- Интервал обновления LED (ms)
    LED_MODE = 127          -- Режим LED: 127 = точки, 0 = цвет
}
```

### `twister.ini`

Конфигурация устройства для MPC:

```ini
[Device]
name=DJ TechTools
model=Midi Fighter Twister

[IO]
input=Midi Fighter Twister MIDI 1,Midi Fighter Twister MIDI 1
```

## Разработка

### Добавление нового экрана

1. Включить `DEBUG = true` в `twister.lua`
2. Переключиться на новый экран в MPC
3. Проверить логи: `journalctl -u acvs -f | grep "Screen changed"`
4. Записать название экрана (например, "Sample Edit")
5. Повернуть кноб 0, посмотреть какая Q-Link меняется на экране
6. Повторить для всех кнобов
7. Добавить маппинг в функцию `twister_to_qlink()`:

```lua
local function twister_to_qlink(encoder_idx)
    if current_screen == "Sample Edit" then
        -- Новый маппинг
        return ...
    elseif current_screen == "Track Mixer" then
        -- ...
    end
end
```

### Тестирование

```bash
# Установить изменения
./install.sh -i

# Смотреть логи в реальном времени
ssh root@192.168.1.116 'journalctl -u acvs -f'
```

## Структура проекта

```
twister-controller/
├── .env.example     # Шаблон конфигурации
├── .env             # Локальные настройки (gitignored)
├── .gitignore
├── README.md        # Этот файл
├── twister.lua      # Controller script
├── twister.ini      # Конфигурация устройства
└── install.sh       # Установщик/удалитель
```

## Как это работает

1. MPC загружает `twister.ini` из `/nvme/MPC Documents/Devices/Twister/`
2. MPC находит `twister.lua` и вызывает `OnLoad()`
3. Скрипт регистрирует MIDI CC для обоих каналов (QLINK и SEND)
4. Скрипт слушает изменения экрана через `mpc.engineMode.CurrentMode:listen()`
5. При повороте кноба Twister отправляет CC на соответствующем канале
6. Скрипт получает CC в `HandleMIDICC()`, определяет текущий экран, мапит кноб на Q-Link
7. Таймер каждые 100ms опрашивает значения Q-Links/Sends и обновляет LED ring на Twister

## Ссылки

- [MIDI Fighter Twister](https://www.midifighter.com/#Twister)
- [MPC Controller Scripts API](https://github.com/open-mpc/mpc-controllers)
- [MPC OS 3.11 Release Notes](https://www.akaipro.com/mpc-release-notes/)

## Лицензия

MIT
