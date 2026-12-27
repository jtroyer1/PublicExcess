# Turns the finished audio into the script files the game loads. Scripts, not fetches, so it runs from a folder with no server.
import sys,json,base64
from lib import *
OUT=sys.argv[1]; os.makedirs(OUT,exist_ok=True); PAD=.12
def mp3(wav,rate,ch): return subprocess.run(['ffmpeg','-v','error','-i',wav,'-ac',str(ch),'-c:a','libmp3lame','-b:a',f'{rate}k','-map_metadata','-1','-f','mp3','-'],capture_output=True,check=True).stdout
b64=lambda b:base64.b64encode(b).decode()
if 'fx' in sys.argv:
    o={}; sz=0
    for f in sorted(glob.glob(B+'out/fx/*.wav')):
        k=os.path.basename(f)[:-4]; st=k in ('win','lose'); a=[0,0]
        if k in ('engine','burn','scrape','crowd','arc'):
            x=load(f); p=int(PAD*SR); g=B+'out/_loop.wav'; save(g,np.concatenate([x[-p:],x,x[:p]])); a=[round(PAD,4),round(PAD+len(x)/SR,4)]; f=g
        d=mp3(f,112 if st else 80,2 if st else 1); sz+=len(d); o[k]=[b64(d)]+a
    open(OUT+'/fx.js','w').write('// Effects and voices. Sources and licences: audio/CREDITS.md\nBS.fxData='+json.dumps(o,separators=(',',':'))+';\n'); print('fx',len(o),'sounds',sz//1024,'KB')
for i in range(3):
    if f'song{i}' in sys.argv:
        inf=json.load(open(B+f'out/song{i}.json')); d=mp3(B+f'out/song{i}.wav',128,2); open(OUT+f'/song{i}.js','w').write(f'// Recorded band, original tune. Sources and licences: audio/CREDITS.md\n(BS.songData||={{}})[{i}]={{a:{inf["loopStart"]:.5f},b:{inf["loopEnd"]:.5f},mp3:"{b64(d)}"}};\n'); print('song',i,len(d)//1024,'KB')
