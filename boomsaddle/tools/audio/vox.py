# Screams and grunts from recorded voices. Where pitch is moved, the throat size is held, so nobody turns into a chipmunk.
import sys
from fx import *
V=[(20,-50),(110,-14),(220,0),(700,1),(1600,3),(3200,4),(6000,1),(10000,-6),(20000,-30)]
def vo(f,semi=0,a=0,b=None,tempo=1.,drive=1.7,formant=True,tail=.18):
    x=load(f)[int(a*SR):int(b*SR) if b else None]; e=np.sqrt(np.convolve(x*x,np.ones(1500)/1500,'same')); on=np.where(e>e.max()*.07)[0]; x=x[max(0,on[0]-200):on[-1]+400]
    if semi or tempo!=1: x=ps(x,semi,formant,tempo)
    return fade(hit(x,drive,V),tail,.004)
O=B+'dl/oga/'; Y=O+'yell/'; S1=OA+'scream-1.mp3'   # all recorded people: four men, and four women's or higher voices
VO=dict(
 scream0=vo(Y+'yell10.wav',drive=1.5), scream1=vo(Y+'yell11.wav',drive=1.5), scream2=vo(Y+'yell2.wav',drive=1.5), scream3=vo(Y+'yell5.wav',drive=1.5), scream4=vo(Y+'yell1.wav',drive=1.5), scream5=vo(Y+'yell4.wav',drive=1.5),
 scream6=vo(Y+'3yell10.wav',drive=1.5), scream7=vo(Y+'3yell6.wav',drive=1.5), scream8=vo(Y+'3yell1.wav',drive=1.5), scream9=vo(Y+'3yell14.wav',tempo=.85,drive=1.5), scream10=vo(Y+'3yell15.wav',tempo=.85,drive=1.5), scream11=vo(Y+'2yell8.wav',drive=1.5), scream12=vo(Y+'2yell5.wav',drive=1.5), scream13=vo(S1,-6.5,.36),
 wail0=vo(O+'f2.ogg',0,tempo=.7), wail1=vo(O+'f2.ogg',-3,tempo=.6), wail2=vo(S1,-1,.36), wail3=vo(O+'f1.ogg',-3,0,1.15), wail4=vo(O+'f1.ogg',-1,1.45,2.75),
 grunt0=vo(Y+'3grunt1.wav'), grunt1=vo(Y+'3grunt4.wav'), grunt2=vo(Y+'3grunt5.wav'), grunt3=vo(Y+'1yell16.wav'), grunt4=vo(Y+'1yell7.wav'), grunt5=vo(Y+'2yell1.wav'), grunt6=vo(Y+'3yell3.wav'), grunt7=vo(Y+'1yell15.wav'))
if __name__=='__main__':
    from PIL import Image,ImageDraw
    W=Image.new('RGB',(9*210,3*250),(30,30,30)); D=ImageDraw.Draw(W)
    for i,(k,x) in enumerate(VO.items()):
        d=-15 if k[0]=='g' else -11; y=x*db(d-loud(x)); y=limit(y,.95) if abs(y).max()>.95 else y; save(B+f'out/fx/{k}.wav',y); z=y[::2]; n=512; h=max(1,min(128,len(z)//110)); fr=np.array([z[a:a+n]*np.hanning(n) for a in range(0,max(1,len(z)-n),h)]); Sx=np.clip((20*np.log10(np.abs(np.fft.rfft(fr))[:,:186]+1e-4)+45)/75,0,1); W.paste(Image.fromarray((Sx.T[::-1]*255).astype('uint8')).resize((202,225)),((i%9)*210+4,(i//9)*250+20)); D.text(((i%9)*210+6,(i//9)*250+4),f'{k} {len(y)/SR:.2f}s {loud(y):.0f}',fill=(255,230,120))
    W.save(B+'out/vox.png')
