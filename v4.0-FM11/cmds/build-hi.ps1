param(
    [string]$DosBox = 'C:\emu\DOSBox-X\dosbox-x.exe',
    [int]$TimeoutSec = 1500
)
# Build the IO.SYS that puts the DOS at the TOP of the RAM, above the screen memory: bin\msdos-high\IO.SYS, for the IBM text VRAM variant (make i HI=1).
#   The shim stores its segment (= the end of the RAM) at 0040:00F0.  IO.SYS (MSINIT) takes it as the end of the DOS memory (MEMORY_SIZE) and runs the
#   DOS (MSDOS.SYS, unchanged) 80KB below it (FINAL_DOS_LOCATION = shim segment - 1400h; with RAM up to EFFFFh that is D800h-EBFFh).
#   The structures of the DOS (buffers, FILES, ...) and SYSINIT live above the DOS up to the end of the RAM.  INT 12h still says 736KB to the programs.
#   Before COMMAND.COM is started SYSINIT writes three arena blocks (MCBs) so that the memory below the DOS becomes one free block:
#     LOW_FREE_START .. B7FEh (free)            the memory below, up to the screen memory
#     B7FFh  (owner 8, system)                  the screen memory B800h-BFFFh and the EMS pool (C000h .. the DOS)
#     DOS-1  (owner 8, system)                  the DOS block, up to the first arena block above it
#   The programs get about 740KB in one piece.  The EMS pool (fmems.asm, -DHI) is C000h .. the DOS.
# The sources are patched in a COPY (build\v4hi), not in place:
#   BIOS\MSEXTRN.INC  EXTRN LOW_FREE_START
#   BIOS\SYSINIT1.ASM LOW_FREE_START variable; the three MCBs before the shell is started
#   BIOS\MSINIT.ASM   FINAL_DOS_LOCATION and MEMORY_SIZE from 0040:00F0 (the old final location is kept in LOW_FREE_START)
$fm = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path               # ...\v4.0-FM11
$mst = Split-Path $fm -Parent
$v4 = Join-Path $mst 'v4.0'                                           # ...\MS-DOS
$work = Join-Path $fm 'build\v4hi'
Remove-Item $work -Recurse -Force -EA 0
New-Item -ItemType Directory -Force "$work" | Out-Null
robocopy $v4 (Join-Path $work 'v4.0') /E /XD bin build diskimage /NFL /NDL /NJH /NJS /NP | Out-Null
$bios = Join-Path $work 'v4.0\src\BIOS'
function Patch($file, $old, $new) {
    $f = Join-Path $bios $file
    $t = [IO.File]::ReadAllText($f)
    if (-not $t.Contains($old)) { throw "$file : text not found: $old" }
    [IO.File]::WriteAllText($f, $t.Replace($old, $new))
}
$nl = "`r`n"
Patch 'MSEXTRN.INC' ("`tEXTRN`tFINAL_DOS_LOCATION:WORD" + $nl) ("`tEXTRN`tFINAL_DOS_LOCATION:WORD" + $nl + "`tEXTRN`tLOW_FREE_START:WORD" + $nl)
Patch 'SYSINIT1.ASM' ("`tPUBLIC`tFINAL_DOS_LOCATION" + $nl) ("`tPUBLIC`tFINAL_DOS_LOCATION" + $nl + "`tPUBLIC`tLOW_FREE_START" + $nl)
Patch 'SYSINIT1.ASM' ("DEVICE_LIST`t`tDD`t00000000" + $nl) ("DEVICE_LIST`t`tDD`t00000000" + $nl + "LOW_FREE_START`t`tDW`t0000`t`t;FM11: where the DOS would be without the high DOS" + $nl)
# the high DOS only when the shim asks for it (0040:00F2h <> 0: the XT configuration with enough RAM); otherwise the stock placement
Patch 'MSINIT.ASM' ("`tADD`tFINAL_DOS_LOCATION,CODE" + $nl) ("`tADD`tFINAL_DOS_LOCATION,CODE" + $nl +
    "`tPUSH`tES" + $nl +
    "`tMOV`tAX,40H" + $nl +
    "`tMOV`tES,AX" + $nl +
    "`tCMP`tWORD PTR ES:[0F2H],0`t;FM11: the shim says whether the DOS goes to the top of the RAM" + $nl +
    "`tPOP`tES" + $nl +
    "`tJE`tFM11_LOW" + $nl +
    "`tMOV`tAX,FINAL_DOS_LOCATION`t;FM11: the DOS runs at the top of the RAM, above the screen memory" + $nl +
    "`tMOV`tLOW_FREE_START,AX" + $nl +
    "`tPUSH`tES" + $nl +
    "`tMOV`tAX,40H" + $nl +
    "`tMOV`tES,AX" + $nl +
    "`tMOV`tAX,ES:[0F0H]`t`t;the segment of the shim = the end of the RAM" + $nl +
    "`tPOP`tES" + $nl +
    "`tMOV`tMEMORY_SIZE,AX`t`t;the memory of the DOS ends there" + $nl +
    "`tSUB`tAX,1400H" + $nl +
    "`tMOV`tFINAL_DOS_LOCATION,AX`t`t;and the DOS runs 80KB below" + $nl +
    "FM11_LOW:" + $nl)
$splice = @"
Skip_Free_SYSINITBASE:			       ;AN013;
	CMP	WORD PTR CS:[LOW_FREE_START],0	;FM11: only with the high DOS
	JNE	FM11_HIDOS
	JMP	FM11_NOSPLICE
FM11_HIDOS:
;FM11: the DOS runs at the top of the RAM: the memory below it becomes one free arena block.  The blocks (an MCB is the paragraph before its block):
;  LOW_FREE_START: free, up to B7FFh-1;  B7FFh: the screen memory B800h.. and the EMS pool, up to the DOS, owner 8 (system);  DOS-1: the DOS block.
	PUSH	AX
	PUSH	BX
	PUSH	CX
	PUSH	DX
	PUSH	SI
	PUSH	DS
	PUSH	ES
	PUSH	CS
	POP	DS
	MOV	AH,52H
	INT	21H			;ES:BX -> the list of lists; ES:[BX-2] = the first arena block
	PUSH	ES
	PUSH	BX
	MOV	DX,ES:[BX-2]		;the first block above the DOS
	MOV	CX,[LOW_FREE_START]
	MOV	SI,[FINAL_DOS_LOCATION]	;the segment of the DOS
	MOV	AX,0B7FFH
	MOV	ES,AX
	MOV	BYTE PTR ES:[0],'M'
	MOV	WORD PTR ES:[1],8
	MOV	AX,SI
	SUB	AX,0B801H		;the block B800h .. DOS-2
	MOV	WORD PTR ES:[3],AX
	MOV	AX,SI
	DEC	AX
	MOV	ES,AX
	MOV	BYTE PTR ES:[0],'M'
	MOV	WORD PTR ES:[1],8
	MOV	AX,DX
	SUB	AX,SI
	MOV	WORD PTR ES:[3],AX
	MOV	ES,CX
	MOV	BYTE PTR ES:[0],'M'
	MOV	WORD PTR ES:[1],0
	MOV	AX,0B7FFH
	SUB	AX,CX
	DEC	AX
	MOV	WORD PTR ES:[3],AX
	POP	BX
	POP	ES
	MOV	ES:[BX-2],CX		;the arena starts at the free block below the DOS
	POP	ES
	POP	DS
	POP	SI
	POP	DX
	POP	CX
	POP	BX
	POP	AX
FM11_NOSPLICE:
"@
$splice = $splice -replace "`r?`n", $nl
Patch 'SYSINIT1.ASM' ("Skip_Free_SYSINITBASE:`t`t`t       ;AN013;" + $nl) ($splice + $nl)
Get-ChildItem $bios -File | Where-Object { $_.Extension -in '.obj', '.exe', '.sys', '.map', '.lst', '.crf', '.com' } | Remove-Item -Force
$log = 'hi.log'
& (Join-Path $fm 'cmds\build.ps1') -V4 (Join-Path $work 'v4.0') -Dir 'BIOS' -Log $log -DosBox $DosBox -TimeoutSec $TimeoutSec | Select-Object -First 10
$sys = Join-Path $bios 'IO.SYS'
if (-not (Test-Path $sys)) { throw 'IO.SYS was not built' }
New-Item -ItemType Directory -Force (Join-Path $fm 'bin\msdos-high') | Out-Null
Copy-Item $sys (Join-Path $fm 'bin\msdos-high\IO.SYS') -Force
Remove-Item (Join-Path $fm 'bin\msdos-high\MSDOS.SYS') -Force -EA 0
Get-Item (Join-Path $fm 'bin\msdos-high\IO.SYS') | Select-Object FullName, Length, LastWriteTime
