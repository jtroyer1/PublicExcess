import sys,json
from band import *; from songs import SONGS
i=int(sys.argv[1]); os.makedirs(B+'out',exist_ok=True); raw=B+f'out/raw{i}.npz'; bars=int(sys.argv[3]) if len(sys.argv)>3 else 0
if 'play' in sys.argv[2]: b,info=render(SONGS[i]); np.savez(raw,**{k:v.astype(np.float32) for k,v in b.items()}); json.dump(info,open(B+f'out/song{i}.json','w'))
if 'mix' in sys.argv[2]:
    info=json.load(open(B+f'out/song{i}.json')); b={k:v.astype(float) for k,v in np.load(raw).items()}
    if bars: b={k:v[:int(bars*info['bar']*SR)] for k,v in b.items()}
    m,parts=mix(b,SONGS[i]); save(B+f'out/song{i}.wav',m); [np.save(B+f'out/{k}{i}.npy',v.astype(np.float32)) for k,v in parts.items()]
