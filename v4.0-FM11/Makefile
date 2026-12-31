# Build the MS-DOS 4.0 FM-11 port (run in WSL, in this folder):  make
#   make           the disk image of a configuration NAME: bin/NAME/fm11dos.img (.d77) (make u: also diskimage/md11base.d77);
#                  make disks: the disk set of doc/diskimage.md (diskimage/md*.d77, see diskimage/README.md);
#                  the work is in build/NAME/ (git ignored, can be deleted); make clean removes build/ bin/ (except bin/msdos-high bin/msdos-kanji bin/fm11: cmds/build-hi.ps1, build-kj.ps1)
#   make CONFLAGS="-DCON_SERIAL"     console on the RS-232C only (default: sub CPU screen/keyboard and RS-232C)
# The normal build: make (= make u) -> bin/unified/fm11dos.d77 (1024 byte sectors): ONE shim for the three configurations (wide / wide + DOS/V VRAM / XT), chosen by
#   CONFIG.SYS (REM FM11=...), see MANUAL.md.  The older compile-time variants below (make w, make i) are kept for the tests.
# Two variants (see doc/build.md):
#   make w               wide-memory variant: bin/wide/    the DOS owns all the RAM, the screen is the sub CPU's (PUT)
#   make i               IBM text VRAM variant: bin/ibm-vram/ B800:0000 is the screen (diffed to the sub CPU), DOS memory ends at 640KB
#   make both            both of them
# Debug builds: make NAME=kd CONFLAGS="-DVRAM_IBM -DKEYDUMP" (raw key codes on the screen)
# IO.SYS, MSDOS.SYS, COMMAND.COM and MSBOOT.BIN come from the original build (cmds/build.ps1) in ../v4.0/src.
SRC     := ../v4.0/src
ifneq ($(origin NAME),command line)
NAME    := wide
endif
IMG     ?= fm11$(NAME)
BLD     = build/$(NAME)
BIN     = bin/$(NAME)
COMMON  := bin/fm11
DISK    := diskimage
FB      := ../../fm11bios
MKFM    := $(FB)/cmds/mkfm11dos
FBMAKE  := $(MAKE) -s --no-print-directory -C $(FB)
NASM    ?= nasm
CXX     ?= g++
CONFLAGS ?=
ORGSYS  := $(SRC)/BIOS/IO.SYS $(SRC)/DOS/MSDOS.SYS $(SRC)/CMD/COMMAND/COMMAND.COM
SYSFILES := $(ORGSYS)
MSDOS   := bin/msdos
TREE     = bin/image/$(IMG)
# the commands of the original build (cmds/build.ps1 -Dir CMD\APPEND,CMD\MEM,...).
# Not here: FORMAT SYS (FORMAT.EXE SYS.EXE replace them), FDISK (no fixed disk), KEYB (the PC keyboard
# hardware), GRAFTABL GRAPHICS (CGA graphics, printer), IFSFUNC FILESYS (no IFS driver for the FM-11),
# FASTOPEN (fixed disks only).  BACKUP looks for
# FORMAT.EXE (CMD/BACKUP/BACKUP.C changed for the FM-11); DISKCOPY DISKCOMP count the partial last cylinder (CMD/DISKCOPY/DISKCOPY.ASM,
# CMD/DISKCOMP/DISKCOMP.ASM changed for the FM-11 media: 1 + 151 x 16 sectors ...)
UTILS := APPEND ASSIGN ATTRIB BACKUP CHKDSK COMP DEBUG DISKCOMP DISKCOPY EDLIN EXE2BIN FC FIND JOIN LABEL
UTILS += MEM MODE MORE NLSFUNC PRINT RECOVER REPLACE RESTORE SHARE SORT SUBST TREE XCOPY
UTILSRC := $(foreach d,$(UTILS),$(firstword $(wildcard $(SRC)/CMD/$d/$d.COM $(SRC)/CMD/$d/$d.EXE)))
UTILFILES := $(addprefix $(MSDOS)/,$(notdir $(UTILSRC)))
# bin/msdos: the MS-DOS files of the original build (IO.SYS MSDOS.SYS COMMAND.COM and the commands)
$(MSDOS)/.stamp: $(ORGSYS) $(UTILSRC)
	@mkdir -p $(MSDOS)
	cp $(ORGSYS) $(UTILSRC) $(MSDOS)/
	touch $@

.PHONY: all w i u u0 u1 u2 u256 u512 both clean tools disks disks2d
.DEFAULT_GOAL := u
all: $(BIN)/fmboot.bin $(BIN)/fmbios.bin $(BIN)/fm11dos.img $(BIN)/fm11dos.d77 $(if $(DISKOUT),$(DISK)/$(IMG).d77)
w: all
# the I variant uses the MSDOS.SYS that runs above the 640KB (cmds/build-hi.ps1 -> bin/msdos-high/MSDOS.SYS) when it exists
# make i HI=1: the DOS above the screen memory (IO.SYS from cmds/build-hi.ps1 -> bin/msdos-high/IO.SYS; needs VRAMTOP=736 and a machine with RAM up to D800h+)
HISYS := bin/msdos-high/IO.SYS
ISYS = $(if $(and $(HI),$(wildcard $(HISYS))),$(HISYS),$(SRC)/BIOS/IO.SYS) $(if $(wildcard bin/msdos-kanji/MSDOS.SYS),bin/msdos-kanji/MSDOS.SYS,$(SRC)/DOS/MSDOS.SYS) $(if $(wildcard bin/msdos-kanji/COMMAND.COM),bin/msdos-kanji/COMMAND.COM,$(SRC)/CMD/COMMAND/COMMAND.COM) $(COMMON)/FM11MODE.COM $(COMMON)/FMNLS.SYS $(FMTOOLS) $(OFFCFG)
VRAMTOP ?= 640
HIFLAGS = $(if $(HI),-DHI)
EMS ?= 1                                # the minimal EMS (src/fmems.asm); make i EMS=0 leaves it out
# the stage 0, the shim, FM11MODE.COM FMNLS.SYS FMDW.SYS DWTIME.COM, mkfm11dos and the test programs come from fm-7-11-misc
# 86/fm11bios (shared with the EDR-DOS port); bin/msdos-kanji/MSDOS.SYS (cmds/build-kj.ps1) = the DBCS DOS, used when it exists
.PHONY: FORCE
$(addprefix $(COMMON)/,FM11MODE.COM FMNLS.SYS FMDW.SYS FMANSI.SYS DWTIME.COM FMHD.SYS): $(COMMON)/%: FORCE
	@mkdir -p $(COMMON)
	@$(FBMAKE) bin/dos/$*
	@cmp -s $(FB)/bin/dos/$* $@ || cp $(FB)/bin/dos/$* $@
# FMHDFMT.COM: the program and the first sectors of a hard disk that boots (without them on the 2D disks but md10dwbt)
$(COMMON)/FMHDFMT.COM: FORCE
	@mkdir -p $(COMMON) build
	@$(FBMAKE) bin/dos/FMHDFMT.STB cmds/mkfm11dos u
	@$(MKFM) hdfmt build/FMHDFMT.COM --prog $(FB)/bin/dos/FMHDFMT.STB --stage0 $(FB)/bin/unified/fmboothd.bin \
	    --msboot $(SRC)/BOOT/MSBOOT.BIN --shim $(FB)/bin/unified/fmbios.bin
	@cmp -s build/FMHDFMT.COM $@ || cp build/FMHDFMT.COM $@
$(COMMON)/KEYT.COM: FORCE
	@mkdir -p $(COMMON)
	@$(FBMAKE) bin/test/keyt.COM
	@cmp -s $(FB)/bin/test/keyt.COM $@ || cp $(FB)/bin/test/keyt.COM $@
$(MKFM) $(FB)/bin/test/FMC.COM: FORCE
	@$(FBMAKE) $(patsubst $(FB)/%,%,$@)
# fm-7-11-misc tools/dskimg (Open Watcom: bld/build.bat FM11): FORMAT.EXE SYS.EXE replace the originals on the MS-DOS disks;
# DSKIMG_R/W DSKCPY DSKFMT (disk <-> image file, copy, format) are on the tool disks (m?)
DSKIMG   := ../../../tools/dskimg/bin/FM11
FMTOOLS  := $(addprefix $(COMMON)/,FORMAT.EXE SYS.EXE)
DSKTOOLS := $(addprefix $(COMMON)/,DSKIMG_R.EXE DSKIMG_W.EXE DSKCPY.EXE DSKFMT.EXE)
# the CONFIG.SYS of the MS-DOS disks: the XT configuration with the others as comments; AUTOEXEC.BAT: DWTIME, then DATE and
# TIME only when no DriveWire host answers
OFFCFG   := src/image/xtdv/CONFIG.SYS src/image/msdos/AUTOEXEC.BAT $(COMMON)/DWTIME.COM
HDTOOLS  := $(addprefix $(COMMON)/,FMHD.SYS FMHDFMT.COM)
# the base disk (md11base): the MS-DOS files, the FM-11 mode tools, FORMAT SYS, CONFIG.SYS (the configurations as comments),
# README.TXT, LICENSE (MIT); no AUTOEXEC.BAT (DOS asks DATE and TIME)
BASECFG  := src/image/base/CONFIG.SYS src/image/base/README.TXT ../LICENSE
$(COMMON)/DSKIMG_R.EXE: $(DSKIMG)/dskimg_r.exe
	@mkdir -p $(COMMON)
	cp $< $@
$(COMMON)/DSKIMG_W.EXE: $(DSKIMG)/dskimg_w.exe
	@mkdir -p $(COMMON)
	cp $< $@
$(COMMON)/DSKCPY.EXE: $(DSKIMG)/dskcpy.exe
	@mkdir -p $(COMMON)
	cp $< $@
$(COMMON)/DSKFMT.EXE: $(DSKIMG)/dskfmt.exe
	@mkdir -p $(COMMON)
	cp $< $@
$(COMMON)/FORMAT.EXE: $(DSKIMG)/format.exe
	@mkdir -p $(COMMON)
	cp $< $@
$(COMMON)/SYS.EXE: $(DSKIMG)/sys.exe
	@mkdir -p $(COMMON)
	cp $< $@
# the ROM save tools (fm-7-11-misc machine/fm-11/romsave): SAVESUB.COM SAVEBIOS.COM RS232T.COM, on the tool disks
ROMSAVE  := ../../../machine/fm-11/romsave/bin/dos
ROMTOOLS := $(addprefix $(COMMON)/,SAVESUB.COM SAVEBIOS.COM RS232T.COM)
$(ROMTOOLS): $(COMMON)/%: $(ROMSAVE)/%
	@mkdir -p $(COMMON)
	cp $< $@
i: $(COMMON)/FM11MODE.COM $(COMMON)/FMNLS.SYS $(FMTOOLS) $(COMMON)/DWTIME.COM
	$(MAKE) NAME=ibm-vram IMG=fm11ibm CONFLAGS="-DVRAM_IBM -DVRAMTOP=$(VRAMTOP) $(if $(filter 1,$(EMS)),-DEMS) $(HIFLAGS)" SYSFILES="$(ISYS)" all
# The boot disk: the sectors after the FM boot track are 1024 bytes (the default), 512 (make u512) or 256 (make u256: the default size of F-BASIC and CP/M) bytes.
SECTOR ?= 1024
SECMK_1024 := --sector1024
SECDEF_1024 := -DSEC1024
SECMK_512 := --sector512
SECDEF_512 := -DSEC512
# make u [CFG=0|1|2]: ONE shim for the three configurations (CFG = the one used when CONFIG.SYS says nothing):
#   0 the wide memory, PUT console, no text VRAM   1 wide + the DOS/V text VRAM just below the shim   2 the XT style, B800h (AX, DOS/V API)
CFG ?= 2
# IO.SYS of cmds/build-hi.ps1 (moves the DOS above the screen only when the shim asks: 0040:00F2h) if it exists
USYS = $(if $(wildcard bin/msdos-high/IO.SYS),bin/msdos-high/IO.SYS,$(SRC)/BIOS/IO.SYS) $(if $(wildcard bin/msdos-kanji/MSDOS.SYS),bin/msdos-kanji/MSDOS.SYS,$(SRC)/DOS/MSDOS.SYS) $(if $(wildcard bin/msdos-kanji/COMMAND.COM),bin/msdos-kanji/COMMAND.COM,$(SRC)/CMD/COMMAND/COMMAND.COM) $(COMMON)/FM11MODE.COM $(COMMON)/FMNLS.SYS $(FMTOOLS) $(BASECFG)
u: $(COMMON)/FM11MODE.COM $(COMMON)/FMNLS.SYS $(COMMON)/FMDW.SYS $(COMMON)/FMANSI.SYS $(HDTOOLS) $(FMTOOLS) $(COMMON)/DWTIME.COM
	$(MAKE) NAME=$(or $(UNAME),unified) IMG=$(or $(UIMG),md11base) CONFLAGS="-DUNIFIED -DDEFCFG=$(CFG) -DVRAMTOP=$(VRAMTOP) $(SECDEF_$(SECTOR))" MKFLAGS="$(SECMK_$(SECTOR))" DISKOUT="$(if $(UIMG),,1)" SYSFILES="$(USYS)" all
u256: ; $(MAKE) u SECTOR=256 UNAME=unified-256 UIMG=md11b256
u512: ; $(MAKE) u SECTOR=512 UNAME=unified-512 UIMG=md11b512
u0: ; $(MAKE) u CFG=0 UNAME=unified-wide UIMG=uniwide
u1: ; $(MAKE) u CFG=1 UNAME=unified-dosv UIMG=unidosv
u2: ; $(MAKE) u CFG=2 UNAME=unified-xt UIMG=unixt
both: w i

$(BLD)/fmboot.bin $(BLD)/fmbios.bin: FORCE
	@mkdir -p $(BLD)
	@$(FBMAKE) shim NAME=$(NAME) CONFLAGS="$(CONFLAGS)"
	@cmp -s $(FB)/bin/$(NAME)/$(@F) $@ || cp $(FB)/bin/$(NAME)/$(@F) $@

# bin/image/IMG: the files of the image as they are put on the disk
$(BLD)/tree.stamp: $(SYSFILES) $(MSDOS)/.stamp
	rm -rf $(TREE)
	@mkdir -p $(TREE) $(BLD)
	cp $(SYSFILES) $(UTILFILES) $(TREE)/
	touch $@
$(BLD)/fm11dos.img: $(MKFM) $(BLD)/fmboot.bin $(BLD)/fmbios.bin $(BLD)/tree.stamp $(SRC)/BOOT/MSBOOT.BIN
	$(MKFM) build $@ --stage0 $(BLD)/fmboot.bin --msboot $(SRC)/BOOT/MSBOOT.BIN --shim $(BLD)/fmbios.bin $(MKFLAGS) --tree $(TREE)
$(BLD)/fm11dos.d77: $(BLD)/fm11dos.img
	$(MKFM) d77 $< $@
$(DISK)/$(IMG).d77: $(BLD)/fm11dos.d77
	@mkdir -p $(DISK)
	cp $< $@
$(BIN)/fm11dos.%: $(BLD)/fm11dos.%
	@mkdir -p $(BIN)
	cp $< $@
$(BIN)/fmboot.bin $(BIN)/fmbios.bin: $(BIN)/%: $(BLD)/%
	@mkdir -p $(BIN)
	cp $< $@

clean:
	$(RM) -r build bin/image bin/msdos bin/unified bin/unified-256 bin/unified-512 bin/unified-1024 bin/unified-wide bin/unified-dosv bin/unified-xt bin/ibm-vram bin/wide

# make tools: the test programs (86/fm11bios test/asm -> its bin/test)
tools: ; @$(FBMAKE) tools

# make disks: the disk set of doc/diskimage.md (diskimage/README.md); only what changed is made again.
# bin/vz (VZ Editor: the COM files and AXFM.DEF of 86/VZ-Misc, the other files of the VZEditor tree), bin/cons (cons samples),
# bin/image/NAME (the files of each image)
VZSRC   := ../../VZEditor
VZMISC  := ../../VZ-Misc
CONSBIN ?= ../../../../cons/bin
VZFILES := VZUS.COM VZUS.DEF VZIBMAX.COM VZIBMAX.DEF VZIBMJ.COM VZIBMJ.DEF VZFL.DEF VMAP.COM ZCOPY.COM LICENSE README.MD
VZALL   := $(addprefix bin/vz/,$(VZFILES))
bin/vz/VZUS.COM: $(VZMISC)/bin/VZUS.COM
	@mkdir -p bin/vz
	cp $< $@
bin/vz/VZUS.DEF: $(VZSRC)/VZ-IBM/VZIBM.DEF
	@mkdir -p bin/vz
	cp $< $@
bin/vz/VZIBMAX.COM: $(VZMISC)/bin/VZIBMAX.COM
	@mkdir -p bin/vz
	cp $< $@
bin/vz/VZIBMJ.COM: $(VZMISC)/bin/VZIBMJ.COM
	@mkdir -p bin/vz
	cp $< $@
bin/vz/VZIBMAX.DEF bin/vz/VZIBMJ.DEF: bin/vz/%.DEF: $(VZSRC)/VZ-IBM/VZIBMJ.DEF $(VZMISC)/src/AXFM.DEF
	@mkdir -p bin/vz
	cat $^ > $@
bin/vz/VZFL.DEF: $(VZSRC)/VZ-IBM/VZFL.DEF
	@mkdir -p bin/vz
	cp $< $@
bin/vz/VMAP.COM: $(VZMISC)/bin/VMAP.COM
	@mkdir -p bin/vz
	cp $< $@
bin/vz/ZCOPY.COM: $(VZMISC)/bin/ZCOPY.COM
	@mkdir -p bin/vz
	cp $< $@
bin/vz/LICENSE: $(VZSRC)/LICENSE
	@mkdir -p bin/vz
	cp $< $@
bin/vz/README.MD: $(VZSRC)/README.md
	@mkdir -p bin/vz
	iconv -f UTF-8 -t CP932 $< | sed 's/\r*$$/\r/' > $@

# the cons samples (CONSBIN): on the DriveWire host image only when they are built
CONSN   := mines:MINES klondike:KLONDI
conssrc  = $(wildcard $(CONSBIN)/watcom-$(1)-dos16-s/$(word 1,$(subst :, ,$(2))).exe)
CONSALL := $(foreach p,$(CONSN),$(if $(call conssrc,pcat,$(p)),bin/cons/P_$(word 2,$(subst :, ,$(p))).EXE) \
           $(if $(call conssrc,dosv,$(p)),bin/cons/V_$(word 2,$(subst :, ,$(p))).EXE))
define consrule
bin/cons/P_$(2).EXE: $(CONSBIN)/watcom-pcat-dos16-s/$(1).exe
	@mkdir -p bin/cons
	cp $$< $$@
bin/cons/V_$(2).EXE: $(CONSBIN)/watcom-dosv-dos16-s/$(1).exe
	@mkdir -p bin/cons
	cp $$< $$@
endef
$(foreach p,$(CONSN),$(eval $(call consrule,$(word 1,$(subst :, ,$(p))),$(word 2,$(subst :, ,$(p))))))

# diskrule NAME BUILDNAME MKFLAGS RAW: the 2HD image diskimage/NAME.d77 (and NAME.img when RAW is set) from the files bin/image/NAME
define diskrule
diskimage/$(1).d77: build/image/$(1).stamp build/$(2)/fmboot.bin build/$(2)/fmbios.bin $(MKFM)
	@mkdir -p diskimage
	$(MKFM) build build/image/$(1).img --stage0 build/$(2)/fmboot.bin --msboot $(SRC)/BOOT/MSBOOT.BIN --shim build/$(2)/fmbios.bin $(3) --tree bin/image/$(1)
	$(MKFM) d77 build/image/$(1).img $$@
	$(if $(4),cp build/image/$(1).img diskimage/$(1).img)
endef
# d2rule NAME: the 2D boot image diskimage/NAME.d77 (the unified shim, stage 0 fmboot2d.bin) from the files bin/image/NAME
define d2rule
diskimage/$(1).d77: build/image/$(1).stamp build/unified/fmboot2d.bin build/unified/fmbios.bin $(MKFM)
	@mkdir -p diskimage
	$(MKFM) build build/image/$(1).2d --2d --stage0 build/unified/fmboot2d.bin --msboot $(SRC)/BOOT/MSBOOT.BIN --shim build/unified/fmbios.bin --tree bin/image/$(1)
	$(MKFM) d77 build/image/$(1).2d $$@
endef
# d2data NAME: the 2D data disk diskimage/NAME.d77 (no boot) of the files bin/image/NAME (the root only)
define d2data
diskimage/$(1).d77: build/image/$(1).stamp $(MKFM)
	@mkdir -p diskimage
	$(MKFM) blank2d build/image/$(1).2d $$(sort $$(wildcard bin/image/$(1)/*))
	$(MKFM) d77 build/image/$(1).2d $$@
endef
build/unified/fmboot2d.bin: build/unified/fmbios.bin FORCE
	@cmp -s $(FB)/bin/unified/fmboot2d.bin $@ || cp $(FB)/bin/unified/fmboot2d.bin $@

# xtdv / wddv: the base without NOTONTOOL (FORMAT.EXE SYS.EXE stay), with dskimg, DriveWire (FMDW.SYS DWTIME), the hard
# disk tools (FMHD.SYS FMHDFMT), Info-ZIP, kkfep (86/kkfep, only when it is built: KKFEP.COM .SYS .TXT, KKDIC.TXT and a
# dictionary as KKDIC.DIC) and the directory VZ
NOTONTOOL := DISKCOPY.COM EDLIN.COM BACKUP.COM
TOOLADD  := $(DSKTOOLS) $(COMMON)/FMDW.SYS $(COMMON)/FMANSI.SYS $(COMMON)/DWTIME.COM $(COMMON)/KEYT.COM $(HDTOOLS) src/image/xtdv/AUTOEXEC.BAT src/image/xtdv/README.TXT
KKBIN    := ../../kkfep/bin
KKFILES  := $(wildcard $(KKBIN)/KKFEP.COM $(KKBIN)/KKFEP.SYS $(KKBIN)/KKFEP.TXT $(KKBIN)/KKDIC.TXT)
# Info-ZIP (86/infozip bld/build.sh, only when it is built): ZIP.EXE UNZIP.EXE and their licenses; to make room, LOWUSE is
# left out of the same disks
IZBIN    := ../../infozip/bin
IZFILES  := $(wildcard $(IZBIN)/UNZIP.EXE $(IZBIN)/UNZIP.LIC $(IZBIN)/ZIP.EXE $(IZBIN)/ZIP.LIC)
LOWUSE   := APPEND.EXE COMP.COM DISKCOMP.COM EXE2BIN.EXE JOIN.EXE NLSFUNC.EXE PRINT.COM RECOVER.COM REPLACE.EXE \
            RESTORE.COM SHARE.EXE SUBST.EXE VZ/VZUS.COM VZ/VZUS.DEF
IZDROP   := $(if $(IZFILES),$(LOWUSE))
# toolrule NAME BASE BUILDNAME MKFLAGS CFG KKDIC RAW DROP (DROP: files left out, e.g. VZ/VZUS.COM)
define toolrule
build/image/$(1).stamp: build/$(3)/tree.stamp $(VZALL) $(TOOLADD) src/image/$(5)/CONFIG.SYS $(if $(KKFILES),$(KKFILES) $(KKBIN)/$(6)) $(IZFILES)
	@mkdir -p build/image
	rm -rf bin/image/$(1)
	cp -r bin/image/$(2) bin/image/$(1)
	rm -f $(addprefix bin/image/$(1)/,$(NOTONTOOL))
	cp $(TOOLADD) src/image/$(5)/CONFIG.SYS bin/image/$(1)/
	mkdir -p bin/image/$(1)/VZ
	cp $(VZALL) bin/image/$(1)/VZ/
	$(if $(KKFILES),cp $(KKFILES) bin/image/$(1)/)
	$(if $(KKFILES),cp $(KKBIN)/$(6) bin/image/$(1)/KKDIC.DIC)
	$(if $(IZFILES),cp $(IZFILES) bin/image/$(1)/)
	$(if $(8),rm -f $(addprefix bin/image/$(1)/,$(8)))
	touch $$@
$(call diskrule,$(1),$(3),$(4),$(7))
endef
$(eval $(call toolrule,md11xtdv,md11base,unified,--sector1024,xtdv,KKD96.DIC,1,$(IZDROP)))
$(eval $(call toolrule,md11wddv,md11base,unified,--sector1024,wddv,KKD96.DIC,,$(IZDROP)))
$(eval $(call toolrule,md11x512,md11b512,unified-512,--sector512,xtdv,KKD64.DIC,,$(IZDROP) ZIP.EXE ZIP.LIC))
$(eval $(call toolrule,md11x256,md11b256,unified-256,,xtdv,KKD64.DIC,,$(LOWUSE) ZIP.EXE ZIP.LIC))

# 2D (299KB on the boot disk): md10xtdv / md10wddv = the DOS, DriveWire, dskimg without DSKCPY, KKFEP; the second disk
# md10dsk2 (B:) = VZ and the 64KB dictionary
D2TOOL := IO.SYS MSDOS.SYS COMMAND.COM CONFIG.SYS README.TXT LICENSE FM11MODE.COM FMNLS.SYS FMDW.SYS FMANSI.SYS DWTIME.COM FMHD.SYS FMHDFMT.COM \
          DSKIMG_R.EXE DSKIMG_W.EXE DSKFMT.EXE CHKDSK.COM MEM.EXE $(if $(KKFILES),KKFEP.COM KKFEP.TXT)
define d2toolrule
build/image/$(1).stamp: build/image/$(2).stamp src/image/xtdv2d/AUTOEXEC.BAT
	rm -rf bin/image/$(1)
	mkdir -p bin/image/$(1)
	cp $(addprefix bin/image/$(2)/,$(D2TOOL)) src/image/xtdv2d/AUTOEXEC.BAT bin/image/$(1)/
	cp $(FB)/bin/dos/FMHDFMT.STB bin/image/$(1)/FMHDFMT.COM
	touch $$@
$(call d2rule,$(1))
endef
$(eval $(call d2toolrule,md10xtdv,md11xtdv))
$(eval $(call d2toolrule,md10wddv,md11wddv))
build/image/md10dsk2.stamp: $(VZALL) $(if $(KKFILES),$(KKBIN)/KKD64.DIC $(KKBIN)/KKDIC.TXT)
	@mkdir -p build/image
	rm -rf bin/image/md10dsk2
	mkdir -p bin/image/md10dsk2
	cp $(VZALL) bin/image/md10dsk2/
	$(if $(KKFILES),cp $(KKBIN)/KKDIC.TXT bin/image/md10dsk2/)
	$(if $(KKFILES),cp $(KKBIN)/KKD64.DIC bin/image/md10dsk2/KKDIC.DIC)
	touch $@
$(eval $(call d2data,md10dsk2))
# md10dsk3: the third disk of the 2D set: FORMAT SYS DSKCPY and UNZIP (ZIP.EXE does not fit beside it)
D3FILES := $(FMTOOLS) $(COMMON)/DSKCPY.EXE $(wildcard $(IZBIN)/UNZIP.EXE $(IZBIN)/UNZIP.LIC)
build/image/md10dsk3.stamp: $(D3FILES)
	@mkdir -p build/image
	rm -rf bin/image/md10dsk3
	mkdir -p bin/image/md10dsk3
	cp $(D3FILES) bin/image/md10dsk3/
	touch $@
$(eval $(call d2data,md10dsk3))

# md10base + md10bas2: the base on 2D, the boot disk with the commands of D2BASE, the rest on the second disk
D2BASE := IO.SYS MSDOS.SYS COMMAND.COM CONFIG.SYS README.TXT LICENSE FM11MODE.COM FMNLS.SYS FORMAT.EXE SYS.EXE \
          ASSIGN.COM CHKDSK.COM DEBUG.COM FIND.EXE LABEL.COM MEM.EXE MODE.COM MORE.COM SORT.EXE TREE.COM
build/image/md10base.stamp: build/unified/tree.stamp
	@mkdir -p build/image
	rm -rf bin/image/md10base bin/image/md10bas2
	mkdir -p bin/image/md10base
	cp -r bin/image/md11base bin/image/md10bas2
	cd bin/image/md10bas2 && mv $(D2BASE) ../md10base/
	touch $@
build/image/md10bas2.stamp: build/image/md10base.stamp
	touch $@
$(eval $(call d2rule,md10base))
$(eval $(call d2data,md10bas2))

# dwbt: the boot disk for the DriveWire disk C: (CONFIG.SYS REM FM11=... FD2); the hard disk image md11_hdd.img has the rest
DWBTSYS := IO.SYS MSDOS.SYS COMMAND.COM FM11MODE.COM FMNLS.SYS LICENSE
DWBTADD := $(COMMON)/FMDW.SYS $(COMMON)/DWTIME.COM $(HDTOOLS) $(addprefix src/image/dwbt/,CONFIG.SYS AUTOEXEC.BAT README.TXT)
define dwbtrule
build/image/$(1).stamp: build/unified/tree.stamp $(DWBTADD)
	@mkdir -p build/image
	rm -rf bin/image/$(1)
	mkdir -p bin/image/$(1)
	cp $(addprefix bin/image/md11base/,$(DWBTSYS)) $(DWBTADD) bin/image/$(1)/
	touch $$@
endef
$(eval $(call dwbtrule,md11dwbt))
$(eval $(call diskrule,md11dwbt,unified,--sector1024,))
$(eval $(call dwbtrule,md10dwbt))
$(eval $(call d2rule,md10dwbt))
KKFULL  := $(wildcard $(KKBIN)/KKDIC.DIC)
# md11_hdd.img: a hard disk (M2242B, volumes of 30MB and 10MB) that boots, also the DriveWire disk of the others
# the root: the DOS, CONFIG.SYS AUTOEXEC.BAT README.TXT, LICENSE.TXT; DOS/: the MS-DOS commands; CMDS/: the added commands, their notes (Shift-JIS); VZ/
# LICENSE.TXT (cmds/mklicense.sh): the list "NAME: LICENSE" and every license text; HOSTLICS = NAME LICENSE FILE ...
HOSTLIC  := $(filter %.TXT %.LIC,$(KKFILES) $(IZFILES))
HOSTLICS := 'MS-DOS 4.0 (DOS\)' 'MIT License' ../LICENSE \
            'FM11MODE FMNLS FMDW DWTIME FMHD FMHDFMT FMC (86/fm11bios)' 'zlib License' $(FB)/LICENSE \
            'FORMAT SYS DSKIMG_R DSKIMG_W DSKCPY DSKFMT (tools/dskimg)' 'zlib License' ../../../tools/LICENSE \
            $(if $(KKFILES),'KKFEP' 'zlib License' $(KKBIN)/KKFEP.TXT \
              'KKDIC.DIC (the dictionary of KKFEP)' 'the notice of Pubdic+' sjis:$(KKBIN)/KKDIC.TXT) \
            $(if $(IZFILES),'UnZip 6.0 (UNZIP.EXE)' 'Info-ZIP license' $(IZBIN)/UNZIP.LIC \
              'Zip 3.0 (ZIP.EXE)' 'Info-ZIP license' $(IZBIN)/ZIP.LIC) \
            'VZ Editor (VZ\)' 'BSD 3-Clause License' bin/vz/LICENSE \
            $(if $(CONSALL),'the samples of cons (P_*.EXE V_*.EXE)' 'Boost Software License 1.0' \
              ../../../tools/drivewire-svr/LICENSE_1_0.txt)
HOSTROOT := $(addprefix src/image/hd/,CONFIG.SYS AUTOEXEC.BAT README.TXT) bin/image/dwhdroot/LICENSE.TXT
HOSTDOS  := bin/image/md11base/COMMAND.COM $(UTILFILES)
HOSTCMDS := $(COMMON)/FM11MODE.COM $(COMMON)/FMNLS.SYS $(FMTOOLS) $(COMMON)/FMDW.SYS $(COMMON)/FMANSI.SYS $(COMMON)/DWTIME.COM $(HDTOOLS) $(DSKTOOLS) \
            $(ROMTOOLS) $(FB)/bin/test/FMC.COM $(CONSALL) $(KKFILES) $(IZFILES) $(KKFULL) $(wildcard $(KKBIN)/KKD96.DIC)
HOSTDOCS := FM11BIOS=$(FB)/doc/usage.md DSKIMG=../../../tools/dskimg/README.md \
            ROMSAVE=../../../machine/fm-11/romsave/README.md \
            $(if $(KKFILES),KKFEP=../../kkfep/README.md) $(if $(IZFILES),INFOZIP=../../infozip/README.md)
HOSTVZ   := $(VZALL) bin/image/dwhdroot/MEMO.TXT
bin/image/dwhdroot/MEMO.TXT: src/image/msdos/MEMO.TXT
	@mkdir -p bin/image/dwhdroot
	iconv -f UTF-8 -t CP932 $< | sed 's/\r*$$/\r/' > $@
bin/image/dwhdroot/LICENSE.TXT: cmds/mklicense.sh ../LICENSE $(FB)/LICENSE ../../../tools/LICENSE $(HOSTLIC) bin/vz/LICENSE
	@mkdir -p bin/image/dwhdroot
	sh cmds/mklicense.sh $@ $(HOSTLICS)
diskimage/md11_hdd.img: build/unified/tree.stamp $(MKFM) $(HOSTROOT) $(HOSTDOS) $(HOSTCMDS) $(HOSTVZ) \
                        $(foreach d,$(HOSTDOCS),$(word 2,$(subst =, ,$(d))))
	@mkdir -p diskimage bin/image/dwhddoc
	@rm -f bin/image/dwhddoc/*.MD
	@for d in $(HOSTDOCS); do \
		iconv -f UTF-8 -t CP932 "$${d#*=}" | sed 's/\r*$$/\r/' > "bin/image/dwhddoc/$${d%%=*}.MD"; \
	done
	rm -rf bin/image/md11_hdd
	mkdir -p bin/image/md11_hdd/DOS bin/image/md11_hdd/CMDS bin/image/md11_hdd/VZ
	cp $(addprefix bin/image/md11base/,IO.SYS MSDOS.SYS COMMAND.COM) $(HOSTROOT) bin/image/md11_hdd/
	cp $(HOSTDOS) bin/image/md11_hdd/DOS/
	cp $(HOSTCMDS) bin/image/dwhddoc/*.MD bin/image/md11_hdd/CMDS/
	cp $(HOSTVZ) bin/image/md11_hdd/VZ/
	$(MKFM) build $@ --hd=M2242B,30 --stage0 $(FB)/bin/unified/fmboothd.bin --msboot $(SRC)/BOOT/MSBOOT.BIN \
	    --shim $(FB)/bin/unified/fmbios.bin --tree bin/image/md11_hdd

# md10kdic: the full dictionary of kkfep (292KB) on a 2D data disk
build/image/md10kdic.stamp: $(KKBIN)/KKDIC.DIC $(KKBIN)/KKDIC.TXT
	@mkdir -p build/image
	rm -rf bin/image/md10kdic
	mkdir -p bin/image/md10kdic
	cp $^ bin/image/md10kdic/
	touch $@
$(eval $(call d2data,md10kdic))

# md11priv (personal, not for release; only when src/image/priv exists): md11xtdv without FMNLS.SYS and FMANSI.SYS,
# with its own CONFIG.SYS AUTOEXEC.BAT README.TXT (KKFEP is not started) and UNLZF.EXE; Micropolis is run from the DriveWire disk
PRIVDISK := $(if $(wildcard src/image/priv/CONFIG.SYS),md11priv)
PRIVDROP := FMNLS.SYS FMANSI.SYS
PRIVADD := $(addprefix src/image/priv/,CONFIG.SYS AUTOEXEC.BAT README.TXT) $(wildcard ../../lzf/bin/UNLZF.EXE)
build/image/md11priv.stamp: build/image/md11xtdv.stamp $(PRIVADD)
	rm -rf bin/image/md11priv
	cp -r bin/image/md11xtdv bin/image/md11priv
	rm -f $(addprefix bin/image/md11priv/,$(PRIVDROP))
	cp $(PRIVADD) bin/image/md11priv/
	touch $@
$(eval $(call diskrule,md11priv,unified,--sector1024,))

# the host tools of test/ (C): simdos = the software model (libunicorn-dev), patch_vsync
build/tools/simdos: test/simdos.c
	@mkdir -p build/tools
	cc -O2 -o $@ $< -lunicorn
build/tools/patch_vsync: test/patch_vsync.c
	@mkdir -p build/tools
	cc -O2 -o $@ $<

# disks: 2D is md10base md10bas2 md10dwbt; disks2d: the other 2D disks
# FM711MISC_EXPERIMENTAL=1: also the experimental disks md11x512 md11x256 (512 / 256 byte sectors)
XDISKS := $(if $(filter 1,$(FM711MISC_EXPERIMENTAL)),md11x512 md11x256)
MDDISKS := md11xtdv md11wddv $(XDISKS) md11dwbt md10base md10bas2 md10dwbt $(PRIVDISK)
MD2DISKS := md10xtdv md10wddv md10dsk2 md10dsk3 $(if $(KKFULL),md10kdic)
disks:
	$(MAKE) u
	$(if $(XDISKS),$(MAKE) u256)
	$(if $(XDISKS),$(MAKE) u512)
	$(MAKE) $(addprefix diskimage/,$(addsuffix .d77,$(MDDISKS))) diskimage/md11_hdd.img
disks2d:
	$(MAKE) u
	$(MAKE) $(addprefix diskimage/,$(addsuffix .d77,$(MD2DISKS)))
