param([int[]]$Vk = @(0x70), [int]$Gap = 150)
# post WM_KEYDOWN/WM_KEYUP of virtual keys to the Fm11 windows (no OS input queue, the focus stays where it is)
Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class K {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc p, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr h, EnumProc p, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint code, uint type);
  public static void Key(uint pid, int vk, int gap) {
    var top = new List<IntPtr>();
    EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p); if (p == pid && IsWindowVisible(h)) top.Add(h); return true; }, IntPtr.Zero);
    uint sc = MapVirtualKey((uint)vk, 0);
    foreach (var t in top) {
      var l = new List<IntPtr>(); l.Add(t);
      EnumChildWindows(t, (h, x) => { l.Add(h); return true; }, IntPtr.Zero);
      foreach (var h in l) PostMessage(h, 0x0100, (IntPtr)vk, (IntPtr)(1 | (sc << 16)));
    }
    System.Threading.Thread.Sleep(gap);
    foreach (var t in top) {
      var l = new List<IntPtr>(); l.Add(t);
      EnumChildWindows(t, (h, x) => { l.Add(h); return true; }, IntPtr.Zero);
      foreach (var h in l) PostMessage(h, 0x0101, (IntPtr)vk, (IntPtr)(1 | (sc << 16) | (3u << 30)));
    }
    System.Threading.Thread.Sleep(gap);
  }
}
'@
$p = Get-Process Fm11 -ErrorAction SilentlyContinue | Where-Object { $_.Path -like '*\dos-fm11\*' } | Select-Object -First 1
if (-not $p) { throw 'Fm11 is not running' }
foreach ($v in $Vk) { [K]::Key([uint32]$p.Id, $v, $Gap) }
