from lib import *
def fftconv(x,h):
    n=len(x)+len(h)-1; N=1<<int(np.ceil(np.log2(n))); return np.fft.irfft(np.fft.rfft(x,N)*np.fft.rfft(h,N),N)[:n]
def curve(pts,n=8192): # minimum-phase filter from (Hz, dB) points
    f=np.fft.rfftfreq(n,1/SR); p=np.array(pts,float); db=np.interp(np.log2(np.maximum(f,8)),np.log2(p[:,0]),p[:,1]); m=np.exp(db/8.686); full=np.concatenate([m,m[-2:0:-1]]); c=np.fft.ifft(np.log(full)).real; w=np.zeros(n); w[0]=1; w[1:n//2]=2; w[n//2]=1; return np.fft.ifft(np.exp(np.fft.fft(c*w))).real[:n//2]
def eq(x,pts): return fftconv(x,curve(pts))[:len(x)]
def shaper(x,drive,bias=.12,os=4): # soft valve clip, oversampled so it does not alias
    n=len(x); N=1<<int(np.ceil(np.log2(n+4096))); X=np.fft.rfft(x,N); Y=np.zeros(N*os//2+1,complex); Y[:len(X)]=X*os; y=np.fft.irfft(Y,N*os); y=np.tanh(y*drive+bias)-np.tanh(bias); return np.fft.irfft(np.fft.rfft(y)[:N//2+1]/os,N)[:n]/np.tanh(drive)
def comp(x,thr,ratio,att=.005,rel=.12,knee=6,side=None): # thr dB
    s=side if side is not None else (x if x.ndim==1 else x.mean(1)); b=32; n=len(s)//b+1; e=np.sqrt(np.add.reduceat(np.pad(s,(0,n*b-len(s)))**2,np.arange(0,n*b,b))/b)+1e-9; L=20*np.log10(e); o=L-thr; g=np.where(o<-knee/2,0,np.where(o>knee/2,o*(1-1/ratio),(o+knee/2)**2/(2*knee)*(1-1/ratio))); ka,kr=np.exp(-b/SR/att),np.exp(-b/SR/rel); y=0; out=np.empty(n)
    for i,v in enumerate(g): y=v+(y-v)*(ka if v>y else kr); out[i]=y
    gain=10**(-np.interp(np.arange(len(s)),np.arange(n)*b+b/2,out)/20); return x*(gain if x.ndim==1 else gain[:,None])
def limit(x,ceil=.89,look=.002,rel=.06): # look-ahead peak limiter
    b=32; pk=np.abs(x).max(1) if x.ndim>1 else np.abs(x); n=len(pk)//b+1; p=np.maximum.reduceat(np.pad(pk,(0,n*b-len(pk))),np.arange(0,n*b,b)); k=int(look*SR/b)+2; p=np.max([np.roll(p,-i) for i in range(-1,k)],0); g=np.minimum(1,ceil/np.maximum(p,1e-9)); kr=np.exp(-b/SR/rel); y=1; out=np.empty(n)
    for i,v in enumerate(g): y=min(v,1-(1-y)*kr); out[i]=y
    gg=np.interp(np.arange(len(pk)),np.arange(n)*b,out); return x*(gg[:,None] if x.ndim>1 else gg)
def spring(seed=0,sec=2.6): # three springs in closed form: a long all-pass chain inside a feedback loop
    N=1<<18; w=2*np.pi*np.fft.rfftfreq(N); z=np.exp(-1j*w); H=0; M=max(2,round(SR/8800)); r=np.random.default_rng(seed)
    for ms,a,fb,v in ((41.3,.63,.74,1),(35.6,.6,.71,.85),(29.4,.57,.68,.6)):
        ms*=1+r.uniform(-.03,.03); ap=((a+z**M)/(1+a*z**M))**46; lp=1/(1+(w*SR/2/np.pi/4300)**6)**.5; loop=z**(ms*SR/1000)*ap*lp; H=H+v*loop/(1+fb*loop)
    f=w*SR/2/np.pi; H=H*(1/(1+(150/np.maximum(f,1))**4)**.5); h=np.fft.irfft(H,N)[:int(sec*SR)]; h*=np.minimum(1,np.arange(len(h))[::-1]/9000); return h/np.sqrt((h**2).sum())
def hall(seed,sec=.9,dec=6.5,bright=.5):
    r=np.random.default_rng(seed); n=int(sec*SR); h=r.standard_normal(n)*np.exp(-np.arange(n)/SR*dec*1.0); h[:int(.004*SR)]=0
    for d in r.uniform(.005,.05,9): h[int(d*SR)]+=r.choice([-1,1])*6*np.exp(-d*20)
    h=eq(h,[(20,-30),(120,-8),(300,0),(3000,0),(6000,-6-12*(1-bright)),(12000,-24),(20000,-40)]); return h/np.sqrt((h**2).sum())
def resamp(x,pos): # 4-point Hermite read at fractional positions
    i=pos.astype(int); f=pos-i; X=np.pad(x,(1,3)); i=np.clip(i,0,len(x)-1)+1; a,b,c,d=X[i-1],X[i],X[i+1],X[i+2]; return ((((-a+3*b-3*c+d)*f+(2*a-5*b+4*c-d))*f+(c-a))*f)*.5+b
def add(buf,y,t,g=1.):
    i=int(round(t*SR)); 
    if i<0: y=y[-i:]; i=0
    n=min(len(y),len(buf)-i)
    if n>0: buf[i:i+n]+=y[:n]*g
def db(v): return 10**(v/20)
