1000 cls
1010 printcenter("Loading Backgrounds!",0)
1020 bload "gameover.pal", $7BFF
1030 loadpal($7BFF, 1)
1040 bload "gameover.bin", $10000
1050 bitmap on
1060 setbitmaplut(0,1)
1070 cls
1080 printcenter("Loading Sprites!",0)
1090 bload "spr_mybasicgame.bin", $30000
1100 sprites on
1110 cls
1120 helloworld()
1130 end
1140 proc helloworld()
1150 sprite 0 image 0 to 16,16
1160 print at 2,8 "Hello"
1170 print at 3,8 "World!"
1180 print at 4,8 "mybasicgame.bas"
1190 endproc
1200 proc loadpal(addr,lutno)
1210 lutaddr=$D000+(lutno*$400)
1220 poke 1,1
1230 for x=0 to 1023:?(lutaddr+x)=?(addr+x):next
1240 endproc
1250 proc setbitmaplut(bitmapno,lutno)
1260 if bitmapno>=0&bitmapno<3&lutno>=0&lutno<4
1270 add$="53504,53512,53520"
1280 value=val(itemget$(add$,bitmapno+1,","))
1290 current=?(value)
1300 poke value,(1|1<<lutno)
1310 endif
1320 endproc
1330 proc printcenter(msg$, yoffset)
1340 xoffset=len(msg$)\2
1350 print at 30+yoffset,(40-xoffset)msg$
1360 endproc
ÿÿÿÿ
