param([string]$Find = '', [switch]$Click)
# List the menu of the running Fm11 main window (text and command id); with -Find TEXT -Click: post that command
# (WM_COMMAND to the window: no focus change, no OS input).  Example: menu.ps1 -Find 'USART' -Click
Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices; using System.Collections.Generic;
public static class M {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern IntPtr GetMenu(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetMenuItemCount(IntPtr m);
  [DllImport("user32.dll")] public static extern IntPtr GetSubMenu(IntPtr m, int i);
  [DllImport("user32.dll")] public static extern uint GetMenuItemID(IntPtr m, int i);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetMenuStringW(IntPtr m, uint i, StringBuilder s, int n, uint flags);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc p, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  public static List<IntPtr> Windows(uint pid) {
    var r = new List<IntPtr>();
    EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p); if (p == pid && IsWindowVisible(h)) r.Add(h); return true; }, IntPtr.Zero);
    return r;
  }
  public static void Walk(IntPtr menu, string path, List<string> o, List<uint> ids) {
    int n = GetMenuItemCount(menu);
    for (int i = 0; i < n; i++) {
      var s = new StringBuilder(256); GetMenuStringW(menu, (uint)i, s, 256, 0x400);
      IntPtr sub = GetSubMenu(menu, i);
      uint id = GetMenuItemID(menu, i);
      string t = path + "/" + s.ToString().Replace("&", "");
      if (sub != IntPtr.Zero) Walk(sub, t, o, ids); else { o.Add(t); ids.Add(id); }
    }
  }
}
'@
$p = Get-Process Fm11 -EA 0 | Select-Object -First 1
if (-not $p) { throw 'Fm11 is not running' }
$h = ([M]::Windows([uint32]$p.Id)) | Select-Object -First 1
$o = New-Object 'System.Collections.Generic.List[string]'; $ids = New-Object 'System.Collections.Generic.List[uint32]'
[M]::Walk([M]::GetMenu($h), '', $o, $ids)
for ($i = 0; $i -lt $o.Count; $i++) {
    if ($Find -and $o[$i] -notlike "*$Find*") { continue }
    '{0,6}  {1}' -f $ids[$i], $o[$i]
    if ($Click) { [M]::PostMessage($h, 0x111, [IntPtr][int]$ids[$i], [IntPtr]::Zero) | Out-Null; break }
}
