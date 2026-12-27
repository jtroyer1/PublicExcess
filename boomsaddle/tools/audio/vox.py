# Screams and grunts from recorded voices. Pitch is moved with the throat size held, so nobody turns into a chipmunk.
import sys
from fx import *
V=[(20,-50),(110,-14),(220,0),(700,1),(1600,3),(3200,4),(6000,1),(10000,-6),(20000,-30)]
def vo(f,semi=0,a=0,b=None,tempo=1.,drive=1.7,formant=True,tail=.18):
    x=load(f)[int(a*SR):int(b*SR) if b else None]; e=np.sqrt(np.convolve(x*x,np.ones(1500)/1500,'same')); on=np.where(e>e.max()*.07)[0]; x=x[max(0,on[0]-200):on[-1]+400]
    if semi or tempo!=1: x=ps(x,semi,formant,tempo)
    return fade(hit(x,drive,V),tail,.004)
S1=OA+'scream-1.mp3'; s0=.36   # the clean part, after the splice
VO=dict(
 scream0=vo(S1,-9,s0,None,.92), scream1=vo(S1,-6.5,s0,None,1.0), scream2=vo(S1,-4,s0,None,1.12), scream3=vo(S1,-1,s0), scream4=vo(S1,-11.5,s0,None,1.05),
 scream5=vo(F+'pdiehi.wav',0,tempo=.72), scream6=vo(F+'pdiehi.wav',3.5,tempo=.8), scream7=vo(F+'ssdth.wav',2,0,.52,tempo=.6), scream8=vo(L+'player/h2odeath.wav',0,.1,1.5,1.15), scream9=vo(F+'pldeth.wav',4,tempo=.7),
 grunt0=vo(F+'pepain.wav',0,0,.5,1.1), grunt1=vo(F+'plpain.wav',0,0,.35), grunt2=vo(F+'vipain.wav',-1,0,.3), grunt3=vo(L+'player/pain1.wav',0), grunt4=vo(F+'pldeth.wav',-1,0,.4,1.3), grunt5=vo(F+'ssdth.wav',0,.0,.5,1.35))
if __name__=='__main__':
    from PIL import Image,ImageDraw
    W=Image.new('RGB',(8*236,2*250),(30,30,30)); D=ImageDraw.Draw(W)
    for i,(k,x) in enumerate(VO.items()):
        d=-11 if k[0]=='s' else -15; y=x*db(d-loud(x)); y=limit(y,.95) if abs(y).max()>.95 else y; save(B+f'out/fx/{k}.wav',y); z=y[::2]; n=512; h=max(1,min(128,len(z)//110)); fr=np.array([z[a:a+n]*np.hanning(n) for a in range(0,max(1,len(z)-n),h)]); Sx=np.clip((20*np.log10(np.abs(np.fft.rfft(fr))[:,:186]+1e-4)+45)/75,0,1); W.paste(Image.fromarray((Sx.T[::-1]*255).astype('uint8')).resize((228,225)),((i%8)*236+4,(i//8)*250+20)); D.text(((i%8)*236+6,(i//8)*250+4),f'{k} {len(y)/SR:.2f}s {loud(y):.0f}',fill=(255,230,120))
    W.save(B+'out/vox.png')
