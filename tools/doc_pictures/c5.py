import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic
p=Pic(960,500,"The same player, another Paula")
X=(24,258,492,726); W=210
def row(y,label,h,boxes):
    p.text(24,y-10,label,13,bold=True,color='#222')
    for x,(kind,title,lines) in zip(X,boxes):
        p.box(x,y,W,h,kind,title,lines,size=12,tsize=13)
    for x in X[:3]:
        p.line([(x+W,y+h//2),(x+W+22,y+h//2)])
row(84,"Amiga: the Paula reads her registers and plays by DMA",80,[
 ('am2cpu',"Thalion's player",["Sonic Arranger, in","AM2_CPU; the VBL","calls its tick"]),
 ('hw',"Paula's registers",["$DFF0A0…: AUDxLC, LEN,","PER, VOL; DMACON"]),
 ('hw',"The Paula",["reads the samples from","chip RAM by DMA,","four channels"]),
 ('hw',"Speaker",["channels 0 and 3 left,","1 and 2 right"])])
row(204,"Falcon: the registers are memory, a mixer does the Paula's work",100,[
 ('am2cpu',"The same player",["taken from AM2_CPU at","build time, unchanged;","the mixer calls its tick","once per 1/50 s of sound"]),
 ('ours',"Paula_schatten",["$200 bytes in memory with","the registers' layout; the","build bends the player's","operands onto it"]),
 ('ours',"The mixer",["musik/MISCHER.S reads","the shadow after every","tick, on the DSP (samples","inside) or on the CPU"]),
 ('machine',"DAC",["16 bit stereo, 12 292 Hz:","the DSP's SSI through","the matrix, or DMA sound"])])
row(344,"ST, STE, TT: Big Alec's arrangement for the YM",100,[
 ('thalion',"Thalion's Set_music",["a song number 1–32,","as on every machine"]),
 ('ours',"Music_routine",["our switch in front of","Thalion's player: with","YM it looks the song up","in MUSIK_YM.INF"]),
 ('files',"Big Alec's player",["MUSIK_YM.BIN, from the","SNDH file at build","time; 14 of 32 songs"]),
 ('machine',"YM2149",["MFP Timer A and D;","Timer B stays the","ST's raster"])])
p.legend(24,468,[('thalion',"Thalion's code"),('am2cpu','from AM2_CPU at build time'),('ours','ours'),('files','outside the repository'),('machine','Atari hardware'),('hw','Amiga hardware')])
p.save(sys.argv[1])
