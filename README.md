# ClientAdmin — RV There Yet?
<img width="345" height="460" alt="image" src="https://github.com/user-attachments/assets/eddc679b-ea2f-45d0-93fc-d6759474a5df" />


**English** | [Русский](#русский)

## English

Client-side Lua mod for **RV There Yet?** on **UE4SS v4.0.0**. It runs locally on the client, does not call server-only functions, and does not spawn items.

### Download

Latest build: [Releases](https://github.com/Ronik3/rv-there-yet-clientadmin/releases/latest).

The archive contains a `ClientAdmin` folder with `enabled.txt`, `Scripts/main.lua`, `README.md`, and `LICENSE`. Extract it into the UE4SS `Mods` folder.

### Features

- Fly / Noclip — camera-direction flight with collision and gravity disabled.
- Speed boost — increased character speed while the toggle is on.
- Air Jump — an extra jump while falling (disabled by default).
- Teleport to the point under the crosshair.
- Teleport to the RV.
- Spectate — cycle through players and teleport to the selected player.
- Item Magnet — pull nearby items toward you.
- Orbit Shield — make items orbit around you.
- Gravity Gun / Yeet — push an item forward.
- ESP / X-Ray — highlight players, vehicles, and interactable objects.
- On-screen panel with the hotkey list and toggle states.

### Hotkeys

| Key | Action |
| --- | --- |
| `F1` | Fly / Noclip toggle |
| `F2` | Speed boost toggle |
| `F3` | Teleport to the point under the crosshair |
| `F4` | Teleport to the RV |
| `F5` | Next player to spectate |
| `F6` | Teleport to the selected player |
| `F7` | Return the camera to yourself |
| `F8` | Item Magnet toggle |
| `F10` | Orbit Shield toggle |
| `F12` | Gravity Gun / Yeet |
| `Home` | Air Jump toggle (disabled by default) |
| `Space` | Air Jump while falling, only when the `Home` toggle is on |
| `Insert` | ESP / X-Ray toggle |
| `LAlt` | Show the hotkey list for 50 seconds |

Fly controls: `WASD`, `Space` up, `LeftCtrl` down, `LeftShift` ×2 speed.

Toggle states are shown at the bottom center of the screen.

`F11` is unused and stays free for fullscreen mode. `F9` is also unused because the RVToolbox menu uses it.

### Installation

1. Install UE4SS v4.0.0 for RV There Yet?.
2. Create the mod folder:

   `<game folder>/Ride/Binaries/Win64/ue4ss/Mods/ClientAdmin/`

3. Copy the files from this repository into it:

   ```text
   enabled.txt
   Scripts/
     main.lua
   ```

4. Launch the game. `UE4SS.log` should contain a line starting with:

   ```text
   [ClientAdmin] loaded
   ```

If AdminTools is installed, disable it: it also uses `LAlt`, so the panels may conflict.

After editing `Scripts/main.lua`, restart the game if Lua mod auto-reloading is disabled in `UE4SS-settings.ini`.

### Verification

Press `LAlt` — the hotkey list appears on the right for 50 seconds. Toggling a feature shows its state at the bottom of the screen, for example `Speed ✓ ON` or `AirJump × OFF`.

### Compatibility

- Game: RV There Yet? (Steam, UE 5.6, Shipping).
- Loader: UE4SS v4.0.0.
- OS: Windows.

Game or UE4SS updates may change class names and break the mod.

### License

MIT — see [LICENSE](LICENSE).

### Disclaimer

This is a client-side mod; use it at your own risk. Using it may violate game or server rules.

## Русский

Клиентский Lua-мод для **RV There Yet?** на **UE4SS v4.0.0**. Работает локально на клиенте, не вызывает серверные функции и не спавнит предметы.

### Скачать

Готовый архив: [Releases](https://github.com/Ronik3/rv-there-yet-clientadmin/releases/latest).

Внутри архива — папка `ClientAdmin` с `enabled.txt`, `Scripts/main.lua`, `README.md` и `LICENSE`. Распакуйте её в папку `Mods` UE4SS.

### Возможности

- Fly / Noclip — полёт по камере, отключение коллизии и гравитации.
- Speed boost — ускорение персонажа, пока тумблер включён.
- Air Jump — дополнительный прыжок в падении (по умолчанию выключен).
- Телепорт к точке под прицелом.
- Телепорт к RV.
- Спектатор: переключение между игроками и телепорт к выбранному игроку.
- Item Magnet — притягивание предметов.
- Orbit Shield — вращение предметов вокруг игрока.
- Gravity Gun / Yeet — импульс предмету вперёд.
- ESP / X-Ray — подсветка игроков, транспорта и интерактивных объектов.
- Экранная панель со списком клавиш и состоянием тумблеров.

### Клавиши

| Клавиша | Действие |
| --- | --- |
| `F1` | Fly / Noclip вкл/выкл |
| `F2` | Speed boost вкл/выкл |
| `F3` | Телепорт к точке под прицелом |
| `F4` | Телепорт к RV |
| `F5` | Следующий игрок для наблюдения |
| `F6` | Телепорт к выбранному игроку |
| `F7` | Вернуть камеру к себе |
| `F8` | Item Magnet вкл/выкл |
| `F10` | Orbit Shield вкл/выкл |
| `F12` | Gravity Gun / Yeet |
| `Home` | Air Jump вкл/выкл (по умолчанию выключен) |
| `Space` | Air Jump в падении, только если включён тумблер `Home` |
| `Insert` | ESP / X-Ray вкл/выкл |
| `LAlt` | Показать список клавиш на 50 секунд |

Управление в полёте: `WASD`, `Space` — вверх, `LeftCtrl` — вниз, `LeftShift` — ускорение ×2.

Состояние тумблеров показывается внизу экрана по центру.

`F11` не используется — остаётся свободным для полноэкранного режима. `F9` также не используется: его занимает меню RVToolbox.

### Установка

1. Установите UE4SS v4.0.0 для RV There Yet?.
2. Создайте папку мода:

   `<папка игры>/Ride/Binaries/Win64/ue4ss/Mods/ClientAdmin/`

3. Скопируйте в неё файлы из репозитория:

   ```text
   enabled.txt
   Scripts/
     main.lua
   ```

4. Запустите игру. В `UE4SS.log` должно появиться сообщение, начинающееся с:

   ```text
   [ClientAdmin] loaded
   ```

Если установлен AdminTools, отключите его: он тоже использует `LAlt`, из-за чего панели могут конфликтовать.

После изменения `Scripts/main.lua` перезапустите игру, если в `UE4SS-settings.ini` отключена автоперезагрузка Lua-модов.

### Проверка

Нажмите `LAlt` — справа появится список клавиш на 50 секунд. При включении и выключении функций внизу экрана показывается их состояние, например `Speed ✓ ON` или `AirJump × OFF`.

### Совместимость

- Игра: RV There Yet? (Steam, UE 5.6, Shipping).
- Загрузчик: UE4SS v4.0.0.
- ОС: Windows.

Обновления игры или UE4SS могут изменить имена классов и сломать мод.

### Лицензия

MIT — см. [LICENSE](LICENSE).

### Дисклеймер

Мод клиентский, используйте его на свой страх и риск. Использование может нарушать правила игры или серверов.
