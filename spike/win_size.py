import ctypes, sys
from ctypes import wintypes
u = ctypes.windll.user32
found = []
@ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
def enum(h, _):
    if u.IsWindowVisible(h):
        n = u.GetWindowTextLengthW(h)
        if n:
            b = ctypes.create_unicode_buffer(n + 1); u.GetWindowTextW(h, b, n + 1)
            if "roblox studio" in b.value.lower(): found.append(h)
    return True
u.EnumWindows(enum, 0)
h = found[0]
u.ShowWindow(h, 3 if sys.argv[1] == "max" else 9)  # 3 maximise, 9 restore
r = wintypes.RECT(); u.GetWindowRect(h, ctypes.byref(r)); print(r.left, r.top, r.right, r.bottom)
