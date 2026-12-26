#define SPRITE_START $30000
#define BG_START $10000
#define BG_PAL_START $7BFF
#define PROJECT_NAME mybasicgame
#define SPRITE_FILE spr_mybasicgame
cls
printcenter("Loading Backgrounds!",0)
bload "gameover.pal", BG_PAL_START
loadpal(BG_PAL_START, 1)
bload "gameover.bin", BG_START
bitmap on
setbitmaplut(0,1)
cls
printcenter("Loading Sprites!",0)
bload "SPRITE_FILE.bin", SPRITE_START
sprites on
cls 
helloworld()
end
proc helloworld()
	sprite 0 image 0 to 16,16
	print at 2,8 "Hello"
	print at 3,8 "World!"
	print at 4,8 "PROJECT_NAME.bas"
endproc
#include <utils.bas>
