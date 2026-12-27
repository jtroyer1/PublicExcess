# Builds every effect from recorded sounds: layered for weight, driven a little, trimmed, and matched in loudness.
import sys,json
from dsp import *
P=B+'dl/game-sound-effects/package/public/sounds/'
OA,FS,IM,SF=P+'opengameart/',P+'freesound/',P+'impact-sounds/',P+'sci-fi-sounds/'
def g(f,rate=1,a=0,b=None):
    x=load(f); x=x[int(a*SR):int(b*SR) if b else None]; x=x/(np.abs(x).max()+1e-9); return resamp(x,np.arange(0,len(x)-3,rate)) if rate!=1 else x.copy()
def lay(*p,sec=None):
    n=int(sec*SR) if sec else max(int(t*SR)+len(x) for x,t,_ in p); o=np.zeros(n); [add(o,x,t,v) for x,t,v in p]; return o
def fade(x,out=.05,inn=.001): x=x.copy(); n=min(len(x),int(out*SR)); x[-n:]*=np.linspace(1,0,n)**1.5; k=int(inn*SR)+1; x[:k]*=np.linspace(0,1,k); return x
def hit(x,drive=1.6,pts=None): x=x/(abs(x).max()+1e-9); x=eq(x,pts) if pts else x; x=x/(abs(x).max()+1e-9)*.9; return shaper(x,drive,.03)
PUNCH=[(20,-30),(45,-6),(90,0),(200,1),(700,2),(2500,5),(6000,5),(11000,0),(20000,-20)]
def loud(x): # loudest 80 ms, ear-weighted
    y=eq(x,[(20,-50),(100,-19),(200,-11),(500,-3),(1000,0),(2500,1.3),(4000,1),(8000,-1),(16000,-7),(20000,-14)]); e=np.sqrt(np.convolve(y**2,np.ones(3528)/3528,'same')); return 20*np.log10(e.max()+1e-9)
def loop(x,sec,xf=.35): # crossfaded so it runs for ever
    n=int(sec*SR); k=int(xf*SR); y=x[:n].copy(); w=np.linspace(0,1,k); y[:k]=y[:k]*w**.5+x[n:n+k]*(1-w)**.5; return y
def ps(x,semi,formant=True,tempo=1.): # pitch without the chipmunk
    r=subprocess.run(['ffmpeg','-v','error','-f','f32le','-ar',str(SR),'-ac','1','-i','-','-af',f"rubberband=pitch={2**(semi/12)}:tempo={tempo}:formant={'preserved' if formant else 'shifted'}:pitchq=quality",'-f','f32le','-'],input=x.astype(np.float32).tobytes(),capture_output=True).stdout; return np.frombuffer(r,np.float32).astype(float)
E={}
# ---- metal, fire and wire
for i in range(3):
    E[f'boom{i}']=(fade(hit(lay((g(SF+f'explosionCrunch_00{[1,3,4][i]}.mp3',.95),0,1),(g(SF+'lowFrequency_explosion_000.mp3',1.1+.1*i),.0,.8),(g(OA+f'car_crash-{i%2+1}.mp3',.72+.08*i),.03,.55),(g(FS+'firework-2.mp3',.6+.1*i,0,.6),0,.7),(g(OA+'thunder-1.mp3',1.25,.75,3.6),.12,.35)),3.2,[(20,-20),(50,0),(120,2),(500,3),(1500,4),(4000,5),(9000,1),(20000,-20)]),.7),-9)
    E[f'ram{i}']=(fade(hit(lay((g(IM+f'impactPlate_heavy_00{i}.mp3',1.05),0,.8),(g(OA+f'clang-{i+1}.mp3',1.5-.15*i,0,.9),.002,.5),(g(OA+f'car_crash-{i%2+1}.mp3',1.3+.12*i,0,.55),0,.6),(g(IM+f'impactMetal_medium_00{i}.mp3',.8),0,.6)),2.2,PUNCH),.2),-12)
    E[f'wall{i}']=(fade(hit(lay((g(OA+f'car_crash-{i%2+1}.mp3',.88+.1*i,0,1.2),0,.9),(g(OA+f'ground_slam-{[1,4,3][i]}.mp3',.9),0,.8),(g(OA+f'clang-{3-i}.mp3',.8,0,1),.01,.3)),2.4,PUNCH),.3),-11)
    E[f'attach{i}']=(fade(hit(lay((g(IM+f'impactMetal_medium_00{i+1}.mp3',1.2),0,.9),(g(OA+f'clang-{i%2+1}.mp3',2.3+.2*i,0,.5),0,.45),(g(OA+f'chain-{[2,3,4][i]}.mp3',.7),.03,.55)),1.8,[(20,-40),(120,-8),(400,0),(2000,3),(6000,3),(12000,-2),(20000,-20)]),.12),-15)
    E[f'thump{i}']=(fade(hit(lay((g(IM+f'impactPunch_heavy_00{i}.mp3',1.15),0,1),(g(IM+f'impactSoft_heavy_00{i}.mp3',1.5),.0,.6),(g(OA+f'ground_slam-{i+2}.mp3',1.1,0,.25),0,.35)),2,[(20,-30),(60,-2),(150,2),(500,6),(1500,7),(4000,3),(9000,-4),(20000,-20)]),.1),-14)
    E[f'clank{i}']=(fade(hit(lay((g(IM+f'impactBell_heavy_00{i}.mp3',.8),0,1),(g(OA+f'clang-{i+1}.mp3',.62,0,1),0,.7),(g(IM+f'impactMining_00{i}.mp3',1),0,.7)),2.2,PUNCH),.4),-12)
for i in range(2):
    E[f'fire{i}']=(fade(hit(lay((g(OA+'whip-1.mp3',1.15+.12*i),.0,.8),(g(IM+f'impactMetal_light_00{i}.mp3',.7),0,.8),(g(OA+f'chain-{3+i}.mp3',.95),.06,.55),(g(OA+f'whoosh-4.mp3',1.6,0,.4),0,.35)),1.8,[(20,-40),(150,-8),(500,1),(2000,2),(8000,1),(20000,-12)]),.12),-16)
    E[f'snap{i}']=(fade(hit(lay((g(OA+'whip-1.mp3',.85+.2*i),0,1),(g(IM+f'impactMetal_light_00{i+2}.mp3',1.4),0,.6),(g(OA+'electric-1.mp3',1.5,i*.8,i*.8+.12),0,.25)),2.4,[(20,-40),(150,-6),(500,1),(2500,4),(20000,-14)]),.12),-13)
    E[f'yank{i}']=(fade(hit(lay((g(OA+'chain-3.mp3',.62+.08*i),0,.8),(g(IM+f'impactPlate_medium_00{i}.mp3',.9),.02,.9),(g(OA+'whip-1.mp3',.7),0,.5)),2.2,PUNCH),.12),-13)
    E[f'whoosh{i}']=(fade(hit(lay((g(OA+'whoosh-4.mp3',.8+.15*i),0,.8),(g(SF+f'thrusterFire_00{i}.mp3',1.1,1,1.8),0,.5)),1.3),.3,.08),-17)
    E[f'skid{i}']=(fade(hit(lay((g(FS+f'tire_skid-{i+1}.mp3',.8),0,.7),(g(IM+'impactPlate_light_000.mp3',.5),0,.4)),1.5),.2),-17)
E['mount']=(fade(hit(lay((g(FS+'lighter-3.mp3',.8,0,.3),0,.5),(g(IM+'impactPlate_medium_002.mp3',.9),0,.6),(g(SF+'thrusterFire_000.mp3',1.25,0,1.0)*np.linspace(1,.15,len(g(SF+'thrusterFire_000.mp3',1.25,0,1.0))),.07,1)),2.4,PUNCH),.35),-13)
E['land']=(fade(hit(lay((g(OA+'ground_slam-4.mp3',.75),0,1),(g(OA+'clang-3.mp3',.8,0,1),0,.6),(g(IM+'impactPlate_heavy_004.mp3',.9),0,.8)),2.4,PUNCH),.3),-12)
E['roll']=(fade(hit(lay((g(OA+'whoosh-4.mp3',1.4),0,.6),(g(IM+'impactSoft_medium_001.mp3',1.2),.12,1)),1.5),.12),-17)
E['dry']=(fade(hit(g(FS+'lighter-3.mp3',1.1,.02,.2)),.05),-18)
E['strain']=(fade(hit(g(FS+'gate-2.mp3',1.4,.0,.45),1.6),.15),-18)
E['steam']=(fade(hit(g(OA+'hiss-1.mp3',.8),1.3),.3),-18)
w=lay((g(OA+'steam_whistle-1.mp3',.84,.25),0,1),(g(OA+'steam_whistle-2.mp3',1.06,.25),0,.8)); E['horn']=(fade(hit(w[:int(1.9*SR)],1.8),.3,.03),-12)
E['siren']=(fade(hit(g(OA+'siren-1.mp3',1.,0,3.2),1.8),.8,.05),-16)
E['ui']=(fade(hit(lay((g(IM+'impactMetal_light_001.mp3',1.3),0,1))),.04),-22)
# ---- crowds
c=load(OA+'crowd-1.mp3'); a=load(OA+'applause-1.mp3'); n=min(len(c),len(a)); mixc=c/abs(c).max()+.35*a[:n].mean()*0; mixc=c[:n]/abs(c).max()+.45*a[:n]/abs(a).max()
E['cheer0']=(fade(mixc[int(1*SR):int(4.2*SR)],1.4,.12),-15); E['cheer1']=(fade(mixc[int(7*SR):int(9.6*SR)],1.2,.12),-15); E['crowd']=(loop(eq(mixc[int(2*SR):],[(20,-40),(200,-6),(600,0),(1800,-3),(4000,-12),(20000,-40)]),8,.8),-21)
# ---- engines, as loops
E['engine']=(loop(hit(g(SF+'spaceEngineLarge_004.mp3')*.8+g(SF+'thrusterFire_001.mp3')[:len(g(SF+'spaceEngineLarge_004.mp3'))]*.7,2.2,[(20,-40),(50,-6),(110,0),(300,2),(900,3),(2500,2),(7000,-3),(20000,-20)]),3.6),-18)
E['burn']=(loop(hit(g(SF+'thrusterFire_002.mp3'),2.6,[(20,-40),(90,-6),(300,1),(1200,4),(4000,4),(9000,0),(20000,-18)]),3.6),-17)
E['scrape']=(loop(hit(g(FS+'gate-3.mp3',.9),1.6,[(20,-40),(250,-6),(700,0),(3000,2),(20000,-20)]),2.4),-20)
# ---- the live ball: a bite when it gets you, and the crackle that builds up to it
E['zap0']=(fade(hit(lay((g(OA+'electric-1.mp3',.8,.1,1.0),0,1),(g(OA+'electric-1.mp3',1.7,2.2,3.4),.0,.7),(g(OA+'whip-1.mp3',.6),0,.8),(g(SF+'lowFrequency_explosion_000.mp3',1.6),0,.6)),3.2,PUNCH),.35),-10)
E['zap1']=(fade(hit(lay((g(OA+'electric-1.mp3',.9,1.4,2.4),0,1),(g(OA+'electric-1.mp3',1.5,3.2,4.4),.0,.7),(g(OA+'whip-1.mp3',.7),0,.8),(g(SF+'lowFrequency_explosion_000.mp3',1.75),0,.6)),3.2,PUNCH),.35),-10)
E['arc']=(loop(hit(g(OA+'electric-1.mp3',1.1),2.4,[(20,-40),(200,-8),(700,0),(3000,3),(9000,1),(20000,-14)]),2.8,.3),-17)
os.makedirs(B+'out/fx',exist_ok=True)
if __name__=='__main__':
    tot=0
    for k,(x,db_) in E.items():
        x=x/(abs(x).max()+1e-9); q=loud(x); y=x*db((db_)-q); y=limit(y,.95) if abs(y).max()>.95 else y; save(B+f'out/fx/{k}.wav',y); print(f"{k:9s} {len(y)/SR:4.2f}s loud {loud(y):5.1f} (want {db_}) peak {abs(y).max():.2f}",end=' | ' if k[-1] in '01' else '\n')
