# Shared helpers for rendering the Boomsaddle band and effects offline. 44.1 kHz float arrays.
import subprocess,numpy as np,glob,os,re
SR=44100; B=os.path.join(os.environ.get('BOOM_WORK','work'),''); S=B+'src/'; _c={}
def load(f,ch=1):
    k=(f,ch)
    if k not in _c:
        r=subprocess.run(['ffmpeg','-v','error','-i',f,'-ac',str(ch),'-ar',str(SR),'-f','f32le','-'],capture_output=True).stdout; x=np.frombuffer(r,np.float32).astype(np.float64); _c[k]=x if ch==1 else x.reshape(-1,ch)
    return _c[k]
def save(f,x):
    x=np.asarray(x,np.float32); subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac',str(1 if x.ndim==1 else x.shape[1]),'-i','-',f],input=x.tobytes(),check=True)
def pitch(x,lo=60,hi=1200):
    a=max(0,int(.06*SR)); w=x[a:a+8192]; 
    if len(w)<2048: w=x[:8192]
    w=w*np.hanning(len(w)); n=32768; A=np.fft.irfft(np.abs(np.fft.rfft(w,n))**2); l,h=int(SR/hi),int(SR/lo); k=np.argmax(A[l:h])+l; y0,y1,y2=A[k-1:k+2]; return SR/(k+.5*(y0-y2)/(y0-2*y1+y2)),A[k]/A[0]
