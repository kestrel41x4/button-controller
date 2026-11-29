# STM32 Nucleo-F446RE Jumper-Wire Game Controller

Touch bare jumper wires to GND and your PC gets **W A S D** (hold) and **Space** (tap).

```
 [jumper wires] --> [Nucleo: ARM assembly] --USB serial--> [PC: bridge.py] --> game keys
```

| Folder | Runs on | What it does |
|---|---|---|
| `firmware/` | the Nucleo | reads the wires, debounces them, sends one byte per event |
| `pc/` | your PC | reads those bytes, presses real keys |

---

## 1. Wiring (6 jumpers, nothing else)

All pins are on the left-side **Arduino header** (CN8, labeled A0–A5), with GND on the
power header (CN6) right above it.

| Key | Board pin | Header label | Behavior |
|---|---|---|---|
| W | PA0 | **A0** | hold |
| A | PA1 | **A1** | hold |
| S | PA4 | **A2** | hold |
| D | PB0 | **A3** | hold |
| Space | PC1 | **A4** | tap, once per touch |
| ground | GND | **GND** | the wire everything touches |

1. Run a jumper from **GND** to the breadboard's ground rail.
2. Plug one jumper into each of **A0–A4** and leave the other end loose.
3. To press a key, touch its loose end to the ground rail. Pull it away to release.

> Touch the wires to **GND only**. Never touch them to 5V or VIN.

The green LED **LD2** lights up while any wire is touching ground. That way you can
check the wiring without the PC.

---

## 2. Build the firmware

Requires the ARM GNU toolchain (`arm-none-eabi-*`) and `make`. Both are already on this PC.

```powershell
cd firmware
make
```

This produces `firmware/controller.bin` (about 520 bytes).

## 3. Flash it

1. Plug the Nucleo into USB. A drive named **NOD_F446RE** appears in File Explorer.
2. Drag `controller.bin` onto that drive.
3. The ST-LINK LED (LD1, near the USB) flashes while it programs. The drive then
   disappears and comes back. That's normal.
4. Touch a wire to GND and **LD2** (green) should light.

If the drive reappears with a `FAIL.TXT` file, read it, then unplug the board, plug it back in and try again.

## 4. Run the PC bridge

One-time setup:

```powershell
python -m pip install -r pc\requirements.txt
```

Then, each time you play:

```powershell
python pc\bridge.py
```

It finds the Nucleo automatically and prints every key event. Click into the game
(or Notepad, to test) so that window has focus, then touch the wires.

- `python pc\bridge.py --list` shows the serial ports, with the Nucleo marked.
- `python pc\bridge.py --port COM5` forces a port.
- Press **Ctrl+C** to stop. Held keys are released automatically, including if the
  USB cable gets pulled.

---

## How it works

**Message format (board to PC, 115200 baud, 8N1):**

| Byte | Meaning |
|---|---|
| `W` `A` `S` `D` | key pressed: hold it down |
| `w` `a` `s` `d` | key released |
| space | tap Space once |

**Debounce:** the firmware checks every pin once a millisecond (SysTick timer). A pin
has to read the same value for **15 ms in a row** before it counts as a change. That
hides the flicker you get when a bare wire scrapes against the rail.

**Space tap:** Space only sends a byte when it goes from released to pressed. After
that, the wire has to be pulled away (and stay away for 15 ms) before another touch
counts. Holding the wire down gives one jump.

**Changing things** (all in `firmware/main.s`):
- Debounce time: `.equ DEBOUNCE_MS, 15`
- Make Space a hold key: change its `key_table` line to `.byte ' ', '_', 0, 0`, then
  add `"_"` handling in `bridge.py`. Or tell Claude to do it.
- Add or move keys: add a `key_table` entry, bump `NUM_KEYS`, and set the pin up in
  `gpio_init`.

## Troubleshooting

| Problem | Fix |
|---|---|
| LED doesn't light | Check that the jumper is in the right header hole and the GND jumper is on the rail. Re-flash. |
| LED lights but the PC does nothing | Is `bridge.py` running and showing "Connected"? Is the game window focused? |
| "Waiting for the Nucleo..." forever | Use `--list`. If no STLink port shows up, install the ST-LINK USB driver (STSW-LINK009). |
| Works in Notepad but not in the game | Run PowerShell **as Administrator** and start the bridge from there. Some games ignore input from non-admin programs. |
| A key "sticks" | Touch and release that wire once, or press Ctrl+C on the bridge. That releases everything. |
