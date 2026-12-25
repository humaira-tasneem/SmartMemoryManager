"""
SMART MEMORY MANAGER - Automated EMU8086 Assembler Build & Verification Script
Verifies that SMART_MEMORY.ASM compiles with 0 errors in EMU8086.
"""

import subprocess
import time
import os
import shutil
import ctypes
from ctypes import wintypes

user32 = ctypes.windll.user32

def test_assembly(source_path="SMART_MEMORY.ASM"):
    print(f"[1/4] Verifying source file: {source_path}")
    if not os.path.exists(source_path):
        print(f"[ERROR] Source file not found: {source_path}")
        return False

    with open(source_path, "r", encoding="utf-8", errors="ignore") as f:
        content = f.read()
    print(f"      Source loaded: {len(content)} characters, {len(content.splitlines())} lines.")

    test_dir = r"C:\testbuild"
    os.makedirs(test_dir, exist_ok=True)
    for f in os.listdir(test_dir):
        try:
            os.remove(os.path.join(test_dir, f))
        except Exception:
            pass

    target_asm = os.path.join(test_dir, "SMART_MEMORY.ASM")
    shutil.copy(source_path, target_asm)
    print(f"[2/4] Prepared assembly workspace in: {test_dir}")

    emu_path = r"C:\emu8086\emu8086.exe"
    if not os.path.exists(emu_path):
        print(f"[ERROR] EMU8086 executable not found at: {emu_path}")
        return False

    print(f"[3/4] Launching EMU8086 assembler (/a {test_dir})...")
    p = subprocess.Popen([emu_path, "/a", test_dir])
    time.sleep(3.5)

    compilation_passed = False
    window_detected = False

    def enum_win(hwnd, lparam):
        nonlocal compilation_passed, window_detected
        buff = ctypes.create_unicode_buffer(256)
        user32.GetWindowTextW(hwnd, buff, 256)
        title = buff.value
        if "assembler status" in title.lower():
            window_detected = True
            def enum_child(chwnd, clparam):
                nonlocal compilation_passed
                cbuff = ctypes.create_unicode_buffer(256)
                user32.GetWindowTextW(chwnd, cbuff, 256)
                if cbuff.value.lower() == "run":
                    compilation_passed = True
                if cbuff.value.lower() == "close":
                    user32.SendMessageW(chwnd, 0x00F5, 0, 0) # Click close
                return True
            user32.EnumChildWindows(hwnd, ctypes.WINFUNCTYPE(ctypes.c_bool, wintypes.HWND, wintypes.LPARAM)(enum_child), 0)
        return True

    user32.EnumWindows(ctypes.WINFUNCTYPE(ctypes.c_bool, wintypes.HWND, wintypes.LPARAM)(enum_win), 0)
    time.sleep(1.0)

    try:
        subprocess.run(["taskkill", "/F", "/PID", str(p.pid)], capture_output=True)
    except Exception:
        pass

    print(f"[4/4] Verifying compilation status...")
    if compilation_passed:
        print("\n" + "="*70)
        print("  BUILD SUCCESS: SMART_MEMORY.ASM compiled cleanly with ZERO errors!")
        print("  EMU8086 generated valid 8086 machine code executable successfully.")
        print("="*70 + "\n")
        return True
    elif window_detected:
        print("\n" + "="*70)
        print("  BUILD FAILED: Assembler status reported syntax or semantic error.")
        print("="*70 + "\n")
        return False
    else:
        print("\n" + "="*70)
        print("  BUILD TIMEOUT / NOTICE: Assembler status window was not captured.")
        print("="*70 + "\n")
        return False

if __name__ == "__main__":
    success = test_assembly()
    exit(0 if success else 1)
