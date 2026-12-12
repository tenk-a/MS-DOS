param([switch]$Fix)
# EF BF BD (U+FFFD) in the sources: the box drawing characters of the comments were lost when the repository
# was converted to UTF-8.  Each one makes a comment line 3 bytes per character, and MASM stops at 128 characters.
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\v4.0\src'))
$bin = '.exe','.obj','.lib','.com','.sys','.bin','.idx','.hlp','.msg','.cpi','.sym','.map','.lnk'
$n = 0
foreach ($f in Get-ChildItem $root -Recurse -File) {
    if ($bin -contains $f.Extension.ToLower() -and $f.Extension.ToLower() -ne '.msg') { continue }
    $b = [IO.File]::ReadAllBytes($f.FullName)
    $hits = 0
    for ($i = 0; $i -lt $b.Length - 2; $i++) { if ($b[$i] -eq 0xEF -and $b[$i+1] -eq 0xBF -and $b[$i+2] -eq 0xBD) { $hits++; $i += 2 } }
    if ($hits -eq 0) { continue }
    $n++
    '{0}  {1}' -f $hits, $f.FullName.Substring($root.Length)
    if ($Fix) {
        $o = New-Object System.Collections.Generic.List[byte]
        for ($i = 0; $i -lt $b.Length; $i++) {
            if ($i -lt $b.Length - 2 -and $b[$i] -eq 0xEF -and $b[$i+1] -eq 0xBF -and $b[$i+2] -eq 0xBD) { $o.Add(0x2D); $i += 2 }
            else { $o.Add($b[$i]) }
        }
        [IO.File]::WriteAllBytes($f.FullName, $o.ToArray())
    }
}
"files: $n"
