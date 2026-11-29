import argparse
import sys
import time

import serial
from serial.tools import list_ports
import pydirectinput

BAUD = 115200
ST_VID = 0x0483
TAP_SECONDS = 0.03

HOLD_KEYS = {"W": "w", "A": "a", "S": "s", "D": "d"}
TAP_KEYS = {" ": "space"}

pydirectinput.PAUSE = 0
pydirectinput.FAILSAFE = False

held = set()


def release_all():
    for key in list(held):
        pydirectinput.keyUp(key)
        print(f"  release {key} (cleanup)")
    held.clear()


def handle_byte(ch):
    if ch in HOLD_KEYS:
        key = HOLD_KEYS[ch]
        if key not in held:
            pydirectinput.keyDown(key)
            held.add(key)
            print(f"  down    {key}")
    elif ch.upper() in HOLD_KEYS:
        key = HOLD_KEYS[ch.upper()]
        if key in held:
            pydirectinput.keyUp(key)
            held.discard(key)
            print(f"  up      {key}")
    elif ch in TAP_KEYS:
        key = TAP_KEYS[ch]
        pydirectinput.keyDown(key)
        time.sleep(TAP_SECONDS)
        pydirectinput.keyUp(key)
        print(f"  tap     {key}")
    else:
        print(f"  (ignored byte {ch!r})")


def find_port():
    for p in list_ports.comports():
        if p.vid == ST_VID:
            return p.device
    return None


def list_all_ports():
    ports = list_ports.comports()
    if not ports:
        print("No serial ports found.")
    for p in ports:
        tag = "  <- Nucleo" if p.vid == ST_VID else ""
        print(f"{p.device}: {p.description}{tag}")


def run(port_arg):
    waiting_msg_shown = False
    while True:
        port = port_arg or find_port()
        if port is None:
            if not waiting_msg_shown:
                print("Waiting for the Nucleo to be plugged in...")
                waiting_msg_shown = True
            time.sleep(1)
            continue

        try:
            with serial.Serial(port, BAUD, timeout=0.1) as ser:
                print(f"Connected on {port}. Touch a wire to GND. Ctrl+C to quit.")
                waiting_msg_shown = False
                while True:
                    data = ser.read(1)
                    if data:
                        handle_byte(data.decode("ascii", errors="replace"))
        except serial.SerialException as e:
            release_all()
            print(f"Lost connection on {port}: {e}")
            print("Retrying in 1 second...")
            time.sleep(1)


def main():
    parser = argparse.ArgumentParser(description="Nucleo WASD+Space bridge")
    parser.add_argument("--port", help="serial port, e.g. COM5 (default: auto)")
    parser.add_argument("--list", action="store_true", help="list serial ports")
    args = parser.parse_args()

    if args.list:
        list_all_ports()
        return

    try:
        run(args.port)
    except KeyboardInterrupt:
        pass
    finally:
        release_all()
        print("Bridge stopped.")


if __name__ == "__main__":
    sys.exit(main())
