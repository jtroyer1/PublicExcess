# Win and lose tags, played by the same band. Same signal path as the tunes.
from band import *
def play(kind):
    st=60/174/4; n=int(4.6*SR); A,Bg=Gtr('green',n,31),Gtr('black',n,32); C1,C2=Gtr('black',n,33),Gtr('green',n,34); D=Drums(n,35); bb=np.zeros(n); h1=np.zeros(n); h2=np.zeros(n); r=np.random.default_rng(36)
    if kind=='win':
        run=[52]*2+[53]*2+[56]*2+[59]*2+[62]*2+[64]*2+[65]*2+[68]*2+[69]*2+[71]*2+[72]*2+[74]*2
        for i,m in enumerate(run):
            for G in (A,Bg): G.pick(m,i*st,st*.97,(1.4 if i%2==0 else .85)*tilt(m),up=i%2==1,choke=.04)
            D.hit('s' if i<16 else 'T' if i<20 else 't',i*st,.5+.02*i)
            if i%4==0: D.hit('k',i*st,.9)
        t=24*st; [horn(h,m,x,d,1,r) for x,d in ((t,st*1.6),(t+3*st,st*1.4),(t+6*st,1.5)) for h,m in ((h1,76),(h2,71))]
        for x in (t,t+3*st,t+6*st):
            [G.pick(m,x+z*.006,1.9 if x>t+5*st else st*2.2,.9,'ord') for z,m in enumerate(CH['E']) for G in (C1,C2)]; D.hit('c',x,1); D.hit('k',x,1); D.hit('S',x,1); bass(bb,40,x,1.6 if x>t+5*st else st*2,1,r)
        for G in (A,Bg): G.pick(76,t+6*st,2.0,1.3,'ord',74,vib=True)
    else:
        for i,(m,l) in enumerate(((56,3),(53,3),(52,2),(48,3),(47,3),(44,2))):
            t=st*sum(x for _,x in ((56,3),(53,3),(52,2),(48,3),(47,3),(44,2))[:i])
            for q in range(l):
                for G in (A,Bg): G.pick(m,t+q*st,st*.97,(1.4 if q==0 else .85)*tilt(m),up=q%2==1,choke=.04)
            D.hit('t',t,.9); D.hit('k',t,.9)
        t=16*st; D.hit('c',t,1); D.hit('k',t,1); D.hit('S',t,1); bass(bb,28,t,1.9,1,r)
        [G.pick(m,t+z*.02,2.0,.9,'ord') for z,m in enumerate((40,47,52,53,59)) for G in (C1,C2)]
        for G in (A,Bg): G.pick(40,t,2.1,1.5,'ord',42,vib=True)
    return dict(l1=A.buf,l2=Bg.buf,c1=C1.buf,c2=C2.buf,bb=bb,h1=h1,h2=h2,dry=D.dry,room=D.room)
if __name__=='__main__':
    os.makedirs(B+'out/fx',exist_ok=True)
    for k in ('win','lose'):
        m,_=mix(play(k),dict(level=.17)); e=np.where(np.abs(m).max(1)>.004)[0][-1]; m=m[:e]; m[-9000:]*=np.linspace(1,0,9000)[:,None]; save(B+f'out/fx/{k}.wav',m); print(k,round(len(m)/SR,2),'s peak',round(float(abs(m).max()),2))
