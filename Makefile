
TITLE := Switch Native PS4
VERSION := 0.2
TITLE_ID := SNPS40001
CONTENT_ID := IV0000-SNPS40001_00-SWITCHNATIVE00001

TOOLCHAIN := $(OO_PS4_TOOLCHAIN)
PROJDIR := SwitchNativePS4
INTDIR := $(PROJDIR)/x64/Debug
CDIR := linux

LD := ld.lld
CC := clang
CXX := clang++

PKGTOOL := $(TOOLCHAIN)/bin/$(CDIR)/PkgTool.Core

LIBS := -lc -lkernel -lc++ -lSceUserService -lSceVideoOut \
        -lSceAudioOut -lScePad -lSceSysmodule -lSceFreeType -lSDL2

CXXFILES := $(wildcard $(PROJDIR)/*.cpp)
CFILES := $(wildcard $(PROJDIR)/*.c)

OBJS := $(patsubst $(PROJDIR)/%.cpp,$(INTDIR)/%.o,$(CXXFILES)) \
        $(patsubst $(PROJDIR)/%.c,$(INTDIR)/%.o,$(CFILES))

CFLAGS := --target=x86_64-pc-freebsd12-elf -fPIC -funwind-tables -c \
          -isysroot $(TOOLCHAIN) \
          -isystem $(TOOLCHAIN)/include \
          -isystem $(TOOLCHAIN)/include/SDL2

CXXFLAGS := $(CFLAGS) -isystem $(TOOLCHAIN)/include/c++/v1

LDFLAGS := -m elf_x86_64 -pie \
           --script $(TOOLCHAIN)/link.x \
           --eh-frame-hdr \
           -L$(TOOLCHAIN)/lib \
           $(LIBS) \
           $(TOOLCHAIN)/lib/crt1.o

.PHONY: all clean check-env

all: check-env $(CONTENT_ID).pkg

check-env:
	@test -n "$(TOOLCHAIN)" || (echo "SDK missing"; exit 1)
	@test -f "$(PROJDIR)/main.cpp" || (echo "main.cpp missing"; exit 1)
	@test -f "$(TOOLCHAIN)/lib/libSDL2.a" || (echo "SDL2 missing"; exit 1)
	@test -f "$(TOOLCHAIN)/lib/crt1.o" || (echo "crt1.o missing"; exit 1)
	@test -x "$$(command -v ld.lld)" || (echo "LLD missing"; exit 1)
	@echo "OpenOrbis listo"

$(INTDIR):
	mkdir -p $(INTDIR)

$(INTDIR)/%.o: $(PROJDIR)/%.cpp | $(INTDIR)
	$(CXX) $(CXXFLAGS) -o $@ $<

$(INTDIR)/%.o: $(PROJDIR)/%.c | $(INTDIR)
	$(CC) $(CFLAGS) -o $@ $<

eboot.bin: $(OBJS)
	$(LD) $(INTDIR)/*.o -o $(INTDIR)/launcher.elf $(LDFLAGS)
	$(TOOLCHAIN)/bin/$(CDIR)/create-fself \
		-in=$(INTDIR)/launcher.elf \
		-out=$(INTDIR)/launcher.oelf \
		--eboot "eboot.bin" --paid 0x3800000000000011

sce_sys/param.sfo: Makefile
	$(PKGTOOL) sfo_new $@
	$(PKGTOOL) sfo_setentry $@ APP_TYPE --type Integer --maxsize 4 --value 1
	$(PKGTOOL) sfo_setentry $@ APP_VER --type Utf8 --maxsize 8 --value '$(VERSION)'
	$(PKGTOOL) sfo_setentry $@ ATTRIBUTE --type Integer --maxsize 4 --value 0
	$(PKGTOOL) sfo_setentry $@ CATEGORY --type Utf8 --maxsize 4 --value 'gd'
	$(PKGTOOL) sfo_setentry $@ CONTENT_ID --type Utf8 --maxsize 48 --value '$(CONTENT_ID)'
	$(PKGTOOL) sfo_setentry $@ SYSTEM_VER --type Integer --maxsize 4 --value 0
	$(PKGTOOL) sfo_setentry $@ TITLE --type Utf8 --maxsize 128 --value '$(TITLE)'
	$(PKGTOOL) sfo_setentry $@ TITLE_ID --type Utf8 --maxsize 12 --value '$(TITLE_ID)'
	$(PKGTOOL) sfo_setentry $@ VERSION --type Utf8 --maxsize 8 --value '$(VERSION)'

$(CONTENT_ID).pkg: eboot.bin sce_sys/param.sfo sce_sys/icon0.png
	$(TOOLCHAIN)/bin/$(CDIR)/create-gp4 -out pkg.gp4 \
		--content-id=$(CONTENT_ID) --files "$^"
	$(PKGTOOL) pkg_build pkg.gp4 .

clean:
	rm -f $(CONTENT_ID).pkg pkg.gp4 eboot.bin sce_sys/param.sfo
	rm -rf $(INTDIR)
