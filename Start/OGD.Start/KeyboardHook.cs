// OGD RetroShell - OGD Start: Windows key and Start button interception.
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
//
// How it works (no system files touched, nothing injected into Explorer):
//  * A low-level keyboard hook watches the Windows key. When Win is pressed and released
//    with no other key in between (so Win+E, Win+R, Win+D... keep working), we send a
//    harmless "mask" key (vk 0xE8, unassigned) before the release: Windows then does NOT
//    open its own Start menu, and we toggle OGD Start instead.
//  * A WinEvent hook sees when the native Start menu comes to the front anyway (click on
//    the Start button, Ctrl+Esc): we close it with a tagged Win press and show ours.
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Windows.Threading;

namespace OGD.Start
{
    internal sealed class KeyboardHook : IDisposable
    {
        const int WH_KEYBOARD_LL = 13;
        const int WM_KEYDOWN = 0x100, WM_KEYUP = 0x101, WM_SYSKEYDOWN = 0x104, WM_SYSKEYUP = 0x105;
        const int VK_LWIN = 0x5B, VK_RWIN = 0x5C, VK_MASK = 0xE8;
        const uint KEYEVENTF_KEYUP = 2;
        static readonly IntPtr OurTag = new(0x4F474453);   // "OGDS" in dwExtraInfo: our own synthetic keys

        readonly Action onToggle;
        readonly Dispatcher ui;
        readonly LowLevelKeyboardProc proc;
        readonly WinEventProc evProc;
        IntPtr hook, evHook;
        bool winDown, otherKey;
        DateTime suppressNativeUntil = DateTime.MinValue;

        public KeyboardHook(Dispatcher dispatcher, Action toggle)
        {
            ui = dispatcher; onToggle = toggle;
            proc = HookProc; evProc = OnForeground;
            using var cur = Process.GetCurrentProcess();
            hook = SetWindowsHookEx(WH_KEYBOARD_LL, proc, GetModuleHandle(cur.MainModule?.ModuleName), 0);
            if (hook == IntPtr.Zero) Log.Write("hook tastiera non installato: " + Marshal.GetLastWin32Error());
            evHook = SetWinEventHook(3 /*EVENT_SYSTEM_FOREGROUND*/, 3, IntPtr.Zero, evProc, 0, 0, 2 /*OUTOFCONTEXT|SKIPOWNPROCESS*/);
        }

        IntPtr HookProc(int code, IntPtr wParam, IntPtr lParam)
        {
            if (code >= 0)
            {
                var k = Marshal.PtrToStructure<KBDLLHOOKSTRUCT>(lParam);
                int msg = wParam.ToInt32();
                bool down = msg == WM_KEYDOWN || msg == WM_SYSKEYDOWN, up = msg == WM_KEYUP || msg == WM_SYSKEYUP;
                if (k.dwExtraInfo == OurTag) return CallNextHookEx(hook, code, wParam, lParam);
                bool isWin = k.vkCode == VK_LWIN || k.vkCode == VK_RWIN;
                if (isWin && down)
                {
                    if (!winDown) { winDown = true; otherKey = false; }
                }
                else if (isWin && up)
                {
                    if (winDown && !otherKey)
                    {
                        // Win alone: mask it so Windows keeps its Start menu closed, then show ours.
                        keybd_event(VK_MASK, 0, 0, OurTag);
                        keybd_event(VK_MASK, 0, KEYEVENTF_KEYUP, OurTag);
                        ui.BeginInvoke(onToggle);
                    }
                    winDown = false;
                }
                else if (down && winDown && k.vkCode != VK_MASK)
                {
                    otherKey = true;   // a Win+<key> shortcut: let Windows handle it
                }
            }
            return CallNextHookEx(hook, code, wParam, lParam);
        }

        void OnForeground(IntPtr h, uint ev, IntPtr hwnd, int idObj, int idChild, uint thread, uint time)
        {
            if (hwnd == IntPtr.Zero || DateTime.Now < suppressNativeUntil) return;
            GetWindowThreadProcessId(hwnd, out uint pid);
            string name;
            try { using var p = Process.GetProcessById((int)pid); name = p.ProcessName; } catch { return; }
            if (!name.Equals("StartMenuExperienceHost", StringComparison.OrdinalIgnoreCase)) return;
            // The native Start menu came up (Start button click, Ctrl+Esc): close it and open ours.
            suppressNativeUntil = DateTime.Now.AddMilliseconds(600);
            keybd_event(VK_LWIN, 0, 0, OurTag);
            keybd_event(VK_LWIN, 0, KEYEVENTF_KEYUP, OurTag);
            ui.BeginInvoke(new Action(() => { System.Threading.Thread.Sleep(80); onToggle(); }));
        }

        public void Dispose()
        {
            if (hook != IntPtr.Zero) { UnhookWindowsHookEx(hook); hook = IntPtr.Zero; }
            if (evHook != IntPtr.Zero) { UnhookWinEvent(evHook); evHook = IntPtr.Zero; }
        }

        [StructLayout(LayoutKind.Sequential)]
        struct KBDLLHOOKSTRUCT { public int vkCode, scanCode, flags, time; public IntPtr dwExtraInfo; }
        delegate IntPtr LowLevelKeyboardProc(int code, IntPtr wParam, IntPtr lParam);
        delegate void WinEventProc(IntPtr hook, uint ev, IntPtr hwnd, int idObject, int idChild, uint thread, uint time);

        [DllImport("user32.dll", SetLastError = true)] static extern IntPtr SetWindowsHookEx(int id, LowLevelKeyboardProc fn, IntPtr mod, uint thread);
        [DllImport("user32.dll")] static extern bool UnhookWindowsHookEx(IntPtr h);
        [DllImport("user32.dll")] static extern IntPtr CallNextHookEx(IntPtr h, int code, IntPtr w, IntPtr l);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr GetModuleHandle(string name);
        [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, IntPtr extra);
        static void keybd_event(int vk, byte scan, uint flags, IntPtr extra) => keybd_event((byte)vk, scan, flags, extra);
        [DllImport("user32.dll")] static extern IntPtr SetWinEventHook(uint min, uint max, IntPtr mod, WinEventProc fn, uint pid, uint thread, uint flags);
        [DllImport("user32.dll")] static extern bool UnhookWinEvent(IntPtr h);
        [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    }
}
