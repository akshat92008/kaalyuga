"""Offline source for the game's adaptive percussion and bowed-drone layers.
Run with Python and NumPy from this directory. Only the PCM renders ship.
"""
from pathlib import Path
import numpy as np, wave
out=Path(__file__).parent/"audio"
out.mkdir(exist_ok=True)
rate=24000
rng=np.random.default_rng(796)
tau=2*np.pi
def event(at,dur,pitch,weight,kind):
    t=np.arange(int(rate*dur))/rate
    hz=73.416*2**(pitch/12)
    pos=int(rate*at)
    n=rng.normal(0,1,len(t))
    phi=hz*t
    env=(1-np.exp(-t*14))*np.minimum(1,(dur-t)*3.3)
    sine=lambda p:np.sin(tau*p)
    if kind=="bow":
        v=np.zeros_like(t)
        for cents in [-.004,.001,.005]:
            f=phi*(1+cents)+.018*sine(4.83*t)+.006*sine(.71*t)
            for j in range(1,9):v+=sine(f*j+.02*j)/(j**1.32)
        v=(v/3+.023*n)*env
    if kind=="reed":
        f=phi+.055*sine(t*4.9)+.11*np.exp(-t*13)
        v=(sine(f)+.15*sine(2*f)+.045*sine(3*f)+n*.021)*env
    if kind=="wire":
        v=sum(sine(phi*j*(1+j*j*.00011))*np.exp(-t*(.51+.46*j))/j for j in range(1,10))
        v*=env*(1+.22*sine(2.7*t))
    if kind=="drum":
        f=phi+1.6*(1-np.exp(-t*29))
        v=(sine(f)+.48*sine(f*1.58)+.2*sine(2.08*f))*np.exp(-t*6.7)+.54*n*np.exp(-t*81)
    if kind=="skin":
        v=(.58*sine(phi*1.02)+.38*sine(phi*1.49)+.35*n)*np.exp(-t*18)
    ix=(pos+np.arange(len(t)))%len(track)
    track[ix]+=v*weight
for layer,beat in enumerate([.91,.53,.48,.4,1.12]):
    track=np.zeros(round(beat*32*rate))
    for b,base in enumerate([[0,0,-2,0],[0,-2,3,0],[0,1,0,-2],[0,0,1,-2],[0,5,3,0]][layer]):
        st=b*8*beat
        event(st,beat*8.5,base,.16,"bow")
        event(st,beat*7.8,base+7,.083,"bow")
        for j in (0,2.5,4,6.5):event(st+beat*j,beat*3.6,12+[0,7,0,12][int(j/2)],.055,"wire")
        if layer in (0,4):
            for j,p in enumerate([[19,20,15],[17,15,12],[10,15,13],[12,7,12]][b]):
                if layer==4 or b%2==0:event(st+(1.+2.1*j)*beat,beat*1.8,p+12,.071,"reed")
        else:
            for j in ([0,3,4,6.5] if layer==1 else [0,1.5,2.5,4,5.5,6,7.5]):
                event(st+beat*j,.82,base-5,.28 if j in (0,4) else .18,"drum")
            for j in ([1,2.75,5,7.] if layer<3 else [.5,1,1.75,2,3,3.5,4.5,5,5.75,6.5,7.25]):
                event(st+beat*j,.31,16+j%3,.143,"skin")
            for j,p in enumerate([0,7,12,10,7,3,1,0]):
                event(st+beat*j,beat*.89,base+p,.118,"bow")
            if layer>=2:
                event(st,beat*3,base+12,.14,"bow")
                event(st+beat*4,beat*3.2,base+15,.104,"bow")
    dry=track.copy()
    for i in range(1,36):track+=np.roll(dry,int(rate*(.03*i+rng.uniform(0,.026))))*.066*np.exp(-i*.084)
    pcm=np.int16(np.clip(track,-1,1)*26900)
    with wave.open(str(out/f"cue{layer}.wav"),"wb") as f:
        f.setparams((1,2,rate,0,"NONE","NONE"));f.writeframes(pcm.tobytes())
    print(layer, len(track)/rate, np.max(np.abs(pcm)), np.std(pcm))

