PROJECT := mybasicgame
SRCDIR := src
BLDDIR := build
SCRDIR := scripts
SPRDIR := sprites
BMPDIR := bitmaps
OBJS   := $(PROJECT).bas

MAME_PATH ?= $(HOME)/github/mame
SD_IMAGE ?= $(BLDDIR)/f256sd.img
# The SD image's filesystem starts at sector 2048 (512 bytes per sector).
SD_OFFSET ?= 1048576

PYTHONPATH := $(shell command -v python3)

.DELETE_ON_ERROR:

$(BLDDIR)/$(OBJS): $(SRCDIR)/game.bas $(SCRDIR)/preprocess.py
	mkdir -p "$(BLDDIR)"
	$(PYTHONPATH) $(SCRDIR)/preprocess.py "$<" --depfile "$@.d" --target "$@" > "$@"


.PHONY: sprites background deploy sprites_deploy bg_deploy dist emulate clean
sprites:
	$(PYTHONPATH) $(SCRDIR)/spritebuild2.py $(SPRDIR)/sprites.def
	mkdir -p "$(BLDDIR)"
	mv graphics.bin "$(BLDDIR)/spr_$(PROJECT).bin"

background:
	mkdir -p "$(BLDDIR)"
	@set -e; \
	for bitmap in "$(BMPDIR)"/*.png; do \
		[ -f "$$bitmap" ] || continue; \
		name=$${bitmap##*/}; \
		"$(PYTHONPATH)" "$(SCRDIR)/png2raw.py" "$$bitmap" "$(BLDDIR)/$${name%.png}" 320 200; \
	done

deploy: $(BLDDIR)/$(OBJS)
	$(PYTHONPATH) fnxmgr.zip --binary $(BLDDIR)/$(OBJS) --address 28000

sprites_deploy:
	@test -t 0 || { echo "sprites_deploy requires an interactive terminal to confirm device copies." >&2; exit 1; }
	cp $(BLDDIR)/spr_$(PROJECT).bin .
	$(PYTHONPATH) fnxmgr.zip --copy spr_$(PROJECT).bin
	rm spr_$(PROJECT).bin
	"$(PYTHONPATH)" "$(SCRDIR)/wait_for_copy.py" "spr_$(PROJECT).bin"

bg_deploy:
	@set -eu; \
	[ -t 0 ] || { echo "bg_deploy requires an interactive terminal to confirm device copies." >&2; exit 1; }; \
	for bitmap in "$(BMPDIR)"/*.png; do \
		[ -f "$$bitmap" ] || continue; \
		name=$${bitmap##*/}; \
		for extension in pal bin; do \
			file=$${name%.png}.$$extension; \
			[ -f "$(BLDDIR)/$$file" ] || { echo "Missing $(BLDDIR)/$$file; run make background first." >&2; exit 1; }; \
			if [ -e "$$file" ] || [ -L "$$file" ]; then \
				echo "Cannot stage $$file: a file with that name already exists in the project root." >&2; exit 1; \
			fi; \
		done; \
	done; \
	staged=; \
	trap '[ -z "$$staged" ] || rm -f -- "$$staged"' 0; \
	trap 'exit 130' INT; \
	trap 'exit 143' TERM; \
	for bitmap in "$(BMPDIR)"/*.png; do \
		[ -f "$$bitmap" ] || continue; \
		name=$${bitmap##*/}; \
		for extension in pal bin; do \
			file=$${name%.png}.$$extension; \
			staged=$$file; \
			cp -- "$(BLDDIR)/$$file" "$$file"; \
			"$(PYTHONPATH)" fnxmgr.zip --copy "$$file"; \
			rm -- "$$file"; \
			staged=; \
			"$(PYTHONPATH)" "$(SCRDIR)/wait_for_copy.py" "$$file"; \
		done; \
	done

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
	rm -f $(BLDDIR)/$(OBJS).d
	rm -f $(BLDDIR)/*.bin
	rm -f $(BLDDIR)/*.pal
	rm -f "$(BLDDIR)/$(PROJECT).zip"

-include $(BLDDIR)/$(OBJS).d
