PROJECT := mybasicgame
SRCDIR := src
BLDDIR := build
SCRDIR := scripts
SPRDIR := sprites
OBJS   := $(PROJECT).bas

MAME_PATH ?= $(HOME)/github/mame
SD_IMAGE ?= $(BLDDIR)/f256sd.img
# The SD image's filesystem starts at sector 2048 (512 bytes per sector).
SD_OFFSET ?= 1048576

PYTHONPATH := $(shell command -v python3)

$(BLDDIR)/$(OBJS): $(SRCDIR)/game.bas
	mkdir -p "$(BLDDIR)"
	$(PYTHONPATH) $(SCRDIR)/number.py < $^ > $(BLDDIR)/$(OBJS) 


.PHONY: sprites deploy sprites_deploy dist emulate clean
sprites:
	$(PYTHONPATH) $(SCRDIR)/spritebuild2.py $(SPRDIR)/sprites.def
	mkdir -p "$(BLDDIR)"
	mv graphics.bin "$(BLDDIR)/spr_$(PROJECT).bin"

deploy:
	$(PYTHONPATH) fnxmgr.zip --binary $(BLDDIR)/$(OBJS) --address 28000

sprites_deploy:
	cp $(BLDDIR)/spr_$(PROJECT).bin .
	$(PYTHONPATH) fnxmgr.zip --copy spr_$(PROJECT).bin
	rm spr_$(PROJECT).bin

dist: $(BLDDIR)/$(OBJS)
	rm -f "$(BLDDIR)/$(PROJECT).zip"
	zip -j "$(BLDDIR)/$(PROJECT).zip" "$(BLDDIR)/$(OBJS)" $(wildcard $(BLDDIR)/*.bin $(BLDDIR)/*.pal)

emulate: $(BLDDIR)/$(OBJS) sprites
	@test -x "$(MAME_PATH)/f256k" || { echo "MAME executable not found: $(MAME_PATH)/f256k" >&2; exit 1; }
	@test -f "$(SD_IMAGE)" || { echo "SD image not found: $(SD_IMAGE)" >&2; exit 1; }
	@set -eu; \
	mount_dir=$$(mktemp -d); \
	mounted=no; \
	trap 'status=$$?; if [ "$$mounted" = yes ]; then sudo umount "$$mount_dir" || status=1; fi; rmdir "$$mount_dir" || status=1; exit "$$status"' 0; \
	trap 'exit 130' INT; \
	trap 'exit 143' TERM; \
	sudo mount -o "loop,offset=$(SD_OFFSET)" "$(SD_IMAGE)" "$$mount_dir"; \
	mounted=yes; \
	sudo cp "$(BLDDIR)/$(OBJS)" $(wildcard $(BLDDIR)/*.bin $(BLDDIR)/*.pal) "$$mount_dir/"; \
	sudo umount "$$mount_dir"; \
	mounted=no
	cd "$(BLDDIR)" && "$(abspath $(MAME_PATH))/f256k" f256k -rompath "$(abspath $(MAME_PATH))/roms" -window -harddisk "$(abspath $(SD_IMAGE))"

clean:
	rm -f $(BLDDIR)/$(OBJS)
	rm -f $(BLDDIR)/*.bin
	rm -f $(BLDDIR)/*.pal
	rm -f "$(BLDDIR)/$(PROJECT).zip"
