from dsp import *
N=dict(C=0,D=2,E=4,F=5,G=7,A=9,B=11)
def midi(s): m=re.match(r'([A-G])(#?)(\d)$',s); return N[m[1]]+(m[2]=='#')+12*(int(m[3])+1)
GDIR=S+'karoryfer.black-and-green-guitars/Samples/'; FL='c db d eb e f gb g ab a bb b'.split()
def gname(n): return FL[n%12]+str(n//12)          # this library calls the low E "e3"
_g={}
def early(x,q): # how sharp the string is while the pick is still on it: the only part a sixteenth note uses
    y=x[int(.012*SR):int(.095*SR)]; y=y*np.hanning(len(y)); f=np.fft.rfftfreq(1<<17,1/SR); X=np.abs(np.fft.rfft(y,1<<17)); c=np.arange(-80,81,2); sc=[sum(np.interp(440*2**((q-69+v/100)/12)*h,f,X)/h**.5 for h in range(1,7)) for v in c]; return q+c[int(np.argmax(sc))]/100
def gsample(g,kind,n,rr):
    n0=min(max(n,40),84 if kind=='ord' else 84); k=(g,kind,n0,rr)
    if k not in _g:
        q=n0
        while True:
            f=GDIR+(f'{g}/ord/twang_{gname(q)}_f_rr{rr+1}.wav' if kind=='ord' else f'{g}/stac/staccato_{gname(q)}_rr{rr+1}.wav')
            if os.path.exists(f): break
            q+=-1 if n0>=62 else 1
        x=load(f); p,v=pitch(x,60,1300); m=69+12*np.log2(p/440); m=m if abs(m-q)<.6 else q; pk=abs(x).max(); a=np.where(abs(x)>pk*.12)[0][0]; x=x[max(0,a-90):]; e=np.sqrt(np.mean(x[:int(.09*SR)]**2)); _g[k]=(x/e*.1,m,early(x,q))
    return _g[k]
class Gtr:
    def __init__(s,g,n,seed): s.g=g; s.buf=np.zeros(n); s.r=np.random.default_rng(seed); s.last=-1
    def pick(s,n,t,dur,v=1.,kind='ord',frm=None,vib=False,up=False,choke=0):
        rr=int(s.r.integers(4)); rr=(rr+1)%4 if rr==s.last else rr; s.last=rr; x,m,me=gsample(s.g,kind,n,rr); m=me if dur<.2 else m; L=int((dur+.004)*SR); tt=np.arange(L)/SR; c=np.full(L,float(n-m))+s.r.normal(0,.025)
        if frm is not None and frm!=n: c+=np.clip(frm-n,-4,4)*np.maximum(0,1-tt/.028)      # the finger is still sliding as the pick lands
        if vib: c+=.22*np.sin(2*np.pi*5.6*tt+.4)*np.clip((tt-.14)/.2,0,1)-(.9*np.clip((tt-dur+.2)/.2,0,1)**2 if dur>.7 else 0)
        pos=np.cumsum(2**(c/12)); pos-=pos[0]; L=min(L,int(np.searchsorted(pos,len(x)-4))); y=resamp(x,pos[:L]); e=np.ones(L); a=30; e[:a]=np.linspace(0,1,a); q=min(L,int(.005*SR)); e[-q:]*=np.linspace(1,0,q)
        y=y*e*v*s.r.uniform(.93,1.05)
        if choke: q_=np.arange(len(y))/SR; hp=y-np.convolve(y,np.ones(24)/24,'same'); y=y*(.2+.8*np.exp(-np.maximum(0,q_-.012)/choke))+hp*1.1*np.exp(-q_/.007)
        if up: y=y-.35*np.convolve(y,np.ones(40)/40,'same')             # up-strokes are thinner
        add(s.buf,y,t+s.r.normal(0,.0016))
DR=S+'virtuosity_drums/Samples/'
KIT={'k':('kick','kick_snoff',4,4,.9),'s':('snare','snare_center',36,0,1.),'S':('snare','snare_rimshot',12,0,1.15),'t':('ltom','ltom_center',16,0,1.),'T':('htom','htom_center',16,0,1.),'c':('crash','crash_crash',3,4,1.),'r':('ride','ride_ride',3,4,2.2),'b':('ride','ride_bell',3,3,1.7),'h':('hh','hh_closed',4,4,1.3)}
class Drums:
    def __init__(s,n,seed): s.dry=np.zeros((n,2)); s.room=np.zeros((n,2)); s.r=np.random.default_rng(seed)
    def hit(s,k,t,v=1.):
        d,nm,L,R,g=KIT[k]; r=s.r
        if R: tag=f'vl{max(1,min(L,int(np.ceil(v*L))))}_rr{r.integers(R)+1}'
        else: tag=f'vl{max(1,min(L,int(round(v*L-r.integers(0,max(1,L//9))))))}'
        t+=r.normal(0,.0022); pan={'k':.5,'s':.47,'S':.47,'t':.72,'T':.36,'c':.3,'r':.7,'b':.7,'h':.32}[k]; v=v**.6*g
        for m,buf in (('mid',s.dry),('room',s.room)):
            f=DR+f'{m}/{d}/{m}_{nm}_{tag}.flac'
            if os.path.exists(f):
                x=load(f)[int(.006*SR):]; x=x[:int((4 if k=='c' else 1.6)*SR)]
                for ch,p in ((0,1-pan),(1,pan)): add(buf[:,ch],x,t,v*(p*2)**.5)
            elif m=='room' and k in 'Sh': add(buf[:,0],load(DR+f'mid/{d}/mid_{nm}_{tag}.flac'),t,v*.3); add(buf[:,1],load(DR+f'mid/{d}/mid_{nm}_{tag}.flac'),t+.004,v*.3)
        if k=='k': add(s.dry[:,0],load(DR+f'kickmic/kick/kickmic_{nm}_{tag}.flac')[int(.006*SR):],t,v*.55); add(s.dry[:,1],load(DR+f'kickmic/kick/kickmic_{nm}_{tag}.flac')[int(.006*SR):],t,v*.55)
BS_={28:'E',29:'F',30:'F#',31:'G',32:'G#',33:'A',34:'A#',35:'B',36:'C',37:'C#',38:'D',39:'D#',40:'E2'}
def bass(buf,n,t,dur,v,r):
    while n>40: n-=12
    while n<28: n+=12
    x=load(S+f'electric-bass-YR/samples/pick/{BS_[n]}.flac'); L=min(len(x),int(dur*SR)); y=x[:L].copy(); y[-300:]*=np.linspace(1,0,300); y[:20]*=np.linspace(0,1,20); add(buf,y,t+r.normal(0,.002),v*r.uniform(.92,1.04))
TP={int(m):f for f in glob.glob(S+'VSCO-2-CE/Brass/Trumpet/susvib/*v2*.wav') for m in [12*(int(re.search(r'_([A-G]#?)(\d)_',f)[2])+2)+N[re.search(r'_([A-G])',f.split('susvib')[-1])[1]]+('#' in f.split('susvib')[-1])]}
def horn(buf,n,t,dur,v,r):
    k=min(TP,key=lambda q:abs(q-n)); x=load(TP[k]); x=x/np.sqrt(np.mean(x[int(.05*SR):int(.8*SR)]**2))*.1; a=np.where(abs(x)>.03)[0][0]; x=x[max(0,a-60):]; p,vv=pitch(x[int(.1*SR):],k and 440*2**((k-69-3)/12),440*2**((k-69+3)/12)); m=69+12*np.log2(p/440); L=int((dur+.03)*SR); tt=np.arange(L)/SR
    c=n-m-.45*np.maximum(0,1-tt/.05)+r.normal(0,.03); pos=np.cumsum(2**(c/12)); L=min(L,int(np.searchsorted(pos,len(x)-4))); y=resamp(x,pos[:L]); e=np.minimum(1,np.arange(L)/250)*np.minimum(1,np.arange(L)[::-1]/1300); e*=1+.5*np.exp(-tt[:L]/.05); add(buf,y*e,t+r.normal(.004,.004),v)
CH={'E':[40,47,52,56,59,64],'F':[41,48,53,57,60,65],'Am':[45,52,57,60,64,69],'A':[45,52,57,61,64,69],'A#':[46,53,58,62,65,70],'Dm':[50,57,62,65,69,74],'Gm':[43,50,55,58,62,67],'B':[47,54,59,63,66,71],'D':[50,57,62,66,69,74],'C':[48,52,55,60,64,67]}
def tilt(n): return 10**(-.022*max(0,n-50))
def parse(s):
    out=[];t=0
    for w in s.split():
        if w=='|': 
            assert t%16==0,(s,t); continue
        if (m:=re.match(r'r(\d+)$',w)): t+=int(m[1]); continue
        if (m:=re.match(r'(\w#?\d)>(\w#?\d)\*(\d+)$',w)):
            a,b,l=midi(m[1]),midi(m[2]),int(m[3]); out+=[(t+i,round(a+(b-a)*(i/(l-1))**1.0),1,'g') for i in range(l)]; t+=l; continue
        m=re.match(r'(\w#?\d)([*\-.])(\d+)$',w); assert m,w; n,l=midi(m[1]),int(m[3])
        if m[2]=='*': out+=[(t+i,n,1,'a' if i==0 else 't') for i in range(l)]
        else: out.append((t,n,l,'n' if m[2]=='-' else 'm'))
        t+=l
    assert t%16==0,(s,t); return out,t//16
BEAT={ # one bar of sixteenths each; capitals and digits set how hard
 'surf':dict(k='9.....7.9.7.....',S='....9.7.....9...',r='9.6.8.6.9.6.8.6.'),
 'drive':dict(k='9...7...9...7...',S='....9.......9.7.',t='9.68..6.9.68..6.',r='9...8...9...8...'),
 'toms':dict(k='9...9...9...9...',t='9.669.6.9.669.6.',T='......7.......78'),
 'gallop':dict(k='9.779.779.779.77',S='....9.......9...',h='9.6.9.6.9.6.9.6.'),
 'bell':dict(k='9.....7.9.7.....',S='....9.7.....9...',b='9.6.8.6.9.6.8.6.')}
def render(song,only=None):
    bpm=song['bpm']; st=60/bpm/4; bar=16*st; P={}
    for k,p in song['parts'].items():
        q=dict(p); q['g'],nb=parse(p['g']); q['n']=nb; q['h']=parse(p['h'])[0] if 'h' in p else []; q['ch']=[c.split('/') for c in p['ch'].split()]; assert len(q['ch'])==nb,(k,len(q['ch']),nb); P[k]=q
    order=song['order']; intro=2; total=intro+sum(P[k]['n'] for k in order); xb=3; T=(total+xb)*bar+3.2; n=int(T*SR)
    A,Bg=Gtr('green',n,1),Gtr('black',n,2); C1,C2=Gtr('black',n,3),Gtr('green',n,4); D=Drums(n,5); bb=np.zeros(n); h1=np.zeros(n); h2=np.zeros(n); r=np.random.default_rng(6); scale=song['scale']
    def seed(s): 
        for i,o in enumerate((A,Bg,C1,C2,D)): o.r=np.random.default_rng(s*10+i); setattr(o,'last',-1)
        return np.random.default_rng(s*10+9)
    # --- opening: a double-picked slide down the low string, the drums rolling in under it
    seed(999); lo=song['root']
    for i in range(32):
        t=i*st; nn=round(lo+24-24*min(1,i/21)**1.1)
        for G,o in ((A,0),(Bg,0)): G.pick(nn,t,st*.97,(1.25 if i%4==0 else .85)*tilt(nn),up=i%2==1,choke=.03)
        if i>=8: D.hit('s' if i<24 else ('T' if i<28 else 't'),t,.35+.65*(i-8)/24)
        if i>=16 and i%4==0: D.hit('k',t,.9)
    D.hit('c',0,.9); D.hit('k',0,1); bass(bb,lo,0,bar*.9,.9,r); bass(bb,lo,bar,bar*.9,.9,r)
    seq=[(k,b) for k in order for b in range(P[k]['n'])]; secs=[i for k in order for i in range(P[k]['n'])]; seq2=seq+seq[:xb]
    for bi,(k,b) in enumerate(seq2):
        q=P[k]; t0=(intro+bi)*bar; idx=bi%len(seq); r=seed(idx+1); last=b==q['n']-1; ev=[e for e in q['g'] if b*16<=e[0]<b*16+16]; ch=q['ch'][b]
        # lead guitar, played twice
        for G in (A,Bg):
            prev=None
            for s,nn,l,typ in ev:
                i=s-b*16; t=t0+i*st
                if typ in 'atg': G.pick(nn,t,st*.97,{'a':1.4,'t':.86 if s%2==0 else .7,'g':.95}[typ]*tilt(nn),'ord',prev if typ=='a' else None,up=s%2==1,choke=.04)
                elif typ=='m': G.pick(nn,t,min(.34,l*st*.95),1.5*tilt(nn),'stac',choke=.06)
                else: G.pick(nn,t,l*st*(.97 if l>2 else .82),1.15*tilt(nn),'ord',nn-2 if l>=6 and i==0 else None,vib=l*st>.3,up=l==1 and s%2==1,choke=0 if l>2 else .05)
                prev=nn
        for s,nn,l,typ in [e for e in q['h'] if b*16<=e[0]<b*16+16]:
            t=t0+(s-b*16)*st; j=nn-3
            while j%12 not in scale: j-=1
            horn(h1,nn,t,l*st*(.93 if l>2 else .72),1,r); horn(h2,j,t+.006,l*st*(.92 if l>2 else .7),.85,r)
        beat=BEAT[q['beat']] if not isinstance(q['beat'],list) else BEAT[q['beat'][b]] if q['beat'][b] else {}; fill=last or q.get('fill')==b
        for i in range(16):
            t=t0+i*st; half=ch[min(len(ch)-1,i*len(ch)//16)]; C=CH[half]
            if fill and i>=8: D.hit('sssSTTtt'[i-8] if beat else 's',t,.62+.05*(i-8)); 
            for kk,pat in beat.items():
                if pat[i]!='.' and not (fill and i>=8 and kk in 'sSrtThb'): D.hit(kk,t,int(pat[i])/9)
            if q.get('stop')==b:
                if i in (0,6): [G.pick(x,t+z*.006,st*4,.8,'ord') for z,x in enumerate(C[:5]) for G in (C1,C2)]; bass(bb,C[0]-12,t,st*4,1,r); D.hit('c',t,1); D.hit('k',t,1); D.hit('S',t,1)
                continue
            if i%2==0: # bass: root, fifth and octave, eighths, all downstrokes
                f=[0,0,7,0,12,0,7,5][i//2] if not q.get('pedal') else 0; w=C[0]-12+(f if (C[0]+f)%12 in scale or f in (0,12) else 0); bass(bb,w,t,st*1.85,(1 if i%4==0 else .84),r)
            chop=q.get('chop','back')
            if chop=='back' and i in (4,6,12): [G.pick(x,t+z*.005,st*1.5,.62 if i!=6 else .5,'stac') for G in (C1,C2) for z,x in enumerate(C[1:5])]
            if chop=='gallop' and i%4 in (0,2,3): [G.pick(x,t+z*.004,st*.9,.5 if i%4 else .66,'stac') for G in (C1,C2) for z,x in enumerate(C[1:4])]
            if chop=='ring' and i==0: [G.pick(x,t+z*.014,bar*.96,.6,'ord') for G in (C1,C2) for z,x in enumerate(C[:6])]
        if b==0 or q.get('crash',-9)==b or bi==0: D.hit('c',t0,.95); D.hit('k',t0,1)
    info=dict(loopStart=(intro+2)*bar,loopEnd=(total+2)*bar,bar=bar,secs=[(k,round((intro+sum(P[x]['n'] for x in order[:i]))*bar,3)) for i,k in enumerate(order)])
    return dict(l1=A.buf,l2=Bg.buf,c1=C1.buf,c2=C2.buf,bb=bb,h1=h1,h2=h2,dry=D.dry,room=D.room),info
def st_(x,p): return np.stack([x*np.cos(p*np.pi/2),x*np.sin(p*np.pi/2)],1)*1.414
def lv(x): return np.sqrt(np.mean(x[np.abs(x)>1e-3*np.abs(x).max()]**2)+1e-12)
CAB=[(20,-40),(60,-16),(95,0),(130,2.5),(220,2),(420,-1),(700,-2),(1200,-.5),(1900,1.5),(2700,2.5),(3600,-1),(4600,-8),(6000,-18),(9000,-34),(20000,-60)]
PRE=[(20,-24),(80,-9),(150,-3),(400,0),(1200,1),(2600,4.5),(5000,6),(9000,2),(20000,-20)]
def amp(x,drive,wet,sd,cab=CAB):
    x=eq(x,PRE); x=x/lv(x)*.16; w=fftconv(eq(x,[(20,-40),(200,-12),(500,0),(2500,2),(4500,-3),(20000,-40)]),spring(sd))[:len(x)]; x=x+w*wet; y=shaper(x,drive); y=eq(y,cab); y=comp(y/lv(y)*.12,-14,1.8,.018,.07); return y/lv(y)*.12
def mix(b,song):
    n=len(b['l1']); lead=st_(amp(b['l1'],1.6,.18,11),.24)+st_(amp(b['l2'],1.8,.18,12),.76)
    rh=(st_(amp(b['c1'],1.2,.3,13),.06)+st_(amp(b['c2'],1.2,.3,14),.94)) if b['c1'].any() else 0*lead
    q=eq(b['bb'],[(20,-20),(45,-2),(80,0),(130,1.5),(250,1),(700,2.5),(1500,5),(2600,0),(5000,-14),(20000,-50)]); q=shaper(q/lv(q)*.2,1.5); q=st_(comp(q/lv(q)*.1,-20,3,.012,.09),.5)
    H=lambda x:eq(x,[(20,-40),(180,-6),(400,1),(900,0),(1800,1),(3000,1),(6000,-3),(10000,-10),(20000,-30)]); hs=[hall(21),hall(22)]
    if b['h1'].any(): a_,b_=H(b['h1']),H(b['h2']); mx=a_+b_; z=st_(a_,.42)+st_(b_,.62)+.4*np.stack([fftconv(mx,hs[0])[:n],fftconv(mx,hs[1])[:n]],1); hh=comp(z/lv(z)*.12,-18,2.2,.01,.12)
    else: hh=0*lead
    d=b['dry']; d=np.stack([eq(d[:,i],[(20,-24),(50,-3),(80,-1),(130,0),(250,1),(450,-1),(1500,3),(4000,6),(8000,8),(14000,5),(20000,-12)]) for i in (0,1)],1); rm=np.stack([eq(b['room'][:,i],[(20,-40),(90,-8),(200,0),(600,1),(3000,4),(8000,2),(20000,-20)]) for i in (0,1)],1); rm=comp(rm/lv(rm)*.1,-24,5,.004,.09); d=d/lv(d)*.12; kit=d+rm*.6; kit=np.stack([shaper(kit[:,i]*.9,1.25,.03) for i in (0,1)],1); kit=comp(kit,-12,2.5,.014,.08)
    G=dict(lead=1.35,rh=.45,bass=1.2,horn=1.45,kit=1.45); G.update(song.get('mix',{})); parts=dict(lead=lead*G['lead'],rh=rh*G['rh'],bass=q*G['bass'],horn=hh*G['horn'],kit=kit*G['kit'])
    e=np.interp(np.arange(n),np.arange(0,n,4410),np.convolve(np.abs(parts['horn']).max(1)[::4410]>.004,np.ones(5)/5,'same')); parts['lead']*=(1-.38*np.clip(e*2,0,1))[:,None]      # guitar steps back for the trumpets
    m=sum(parts.values()); m=comp(m,-12,1.7,.02,.12); m=np.stack([eq(m[:,i],[(20,-24),(40,-2),(70,0),(250,0),(1000,0),(3500,0),(8000,2),(14000,2),(20000,-8)]) for i in (0,1)],1); m=np.stack([shaper(m[:,i],1.05,.03) for i in (0,1)],1); m=m/np.sqrt(np.mean(m**2))*song.get('level',.2); return limit(m,.89),parts
