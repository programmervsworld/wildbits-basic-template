PROJECT := mybasicgame
SRCDIR := src
BLDDIR := build
SCRDIR := scripts
SPRDIR := sprites
OBJS   := $(PROJECT).bas

PYTHONPATH := $(shell command -v python3)

$(BLDDIR)/$(OBJS): $(SRCDIR)/game.bas
	mkdir -p "$(BLDDIR)"
	$(PYTHONPATH) $(SCRDIR)/number.py < $^ > $(BLDDIR)/$(OBJS) 


.PHONY: sprites deploy sprites_deploy dist clean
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

clean:
	rm -f $(BLDDIR)/$(OBJS)
	rm -f $(BLDDIR)/*.bin
	rm -f $(BLDDIR)/*.pal
	rm -f "$(BLDDIR)/$(PROJECT).zip"
