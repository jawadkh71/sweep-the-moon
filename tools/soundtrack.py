"""Render original Meridian field cues and a quiet, seamless 32-second ambient loop."""
import array
import math
import random
import shutil
import subprocess
import tempfile
import wave
from pathlib import Path
root = Path(__file__).resolve().parents[1] / "audio"
root.mkdir(exist_ok=True)
sr = 22050
tau = math.tau
rng = random.Random(74)
def write(name, samples, music=False):
    with tempfile.TemporaryDirectory() as folder:
        source = Path(folder) / "source.wav"
        with wave.open(str(source), "wb") as f:
            f.setparams((1,2,sr,0,"NONE","not compressed"))
            f.writeframes(array.array("h",(int(32700*max(-0.95,min(.95,v))) for v in samples)).tobytes())
        if music:
            subprocess.run(["ffmpeg","-hide_banner","-loglevel","error","-y","-i",str(source),"-c:a","libvorbis","-q:a","4",str(root/(name+".ogg"))],check=True)
        else: shutil.copyfile(source,root/(name+".wav"))
def tone_notes(notes,duration):
    for i in range(round(duration*sr)):
        t=i/sr; val=0
        for start,freq,amp,decay in notes:
            u=t-start
            if u>=0: val+=amp*min(1,u*110)*math.exp(-u/decay)*(math.sin(tau*freq*u)+.18*math.sin(tau*freq*2*u))
        yield val*min(1,(duration-t)*50)
for name,notes,duration in [
    ("gate",[(0,440,.23,.095),(.075,660,.21,.16)],.6),
    ("button_click",[(0,380,.16,.022),(.014,570,.09,.022)],.11),
    ("upgrade_buy",[(0,293.66,.25,.12),(.07,440,.21,.13),(.14,587.33,.2,.22)],1),
    ("ad_reward",[(0,440,.22,.1),(.08,554.37,.21,.15),(.16,739.99,.21,.2)],1),
    ("discovery",[(0,220,.19,.5),(.16,329.63,.2,.4),(.35,440,.18,.6),(.66,554.37,.15,.9)],2.8),
    ("prestige",[(0,146.83,.25,.8),(.22,220,.2,.6),(.5,329.63,.21,.8),(.8,587.33,.16,.8)],3),
    ("dust_tick",[(0,880,.06,.04)],.22)]:
    write(name,tone_notes(notes,duration))
def fx(kind,dt):
    previous=0
    for i in range(int(sr*dt)):
        t=i/sr; x=t/dt; noise=rng.uniform(-1,1); previous=.81*previous+.19*noise
        env=min(1,t*100)*(1-x)**1.8
        if kind=="scan": y=.25*math.sin(tau*(270*t+780*t*t))+.08*math.sin(tau*(405*t+970*t*t))
        elif kind=="glide": y=previous*.9+.14*math.sin(tau*(65*t+80*t*t))
        else: y=.35*previous+.07*math.sin(tau*(540*t-330*t*t))
        yield y*env
for name,duration in [("scan",.86),("sweep",.22),("glide",.65)]:write(name,fx(name,duration))
def pad():
    chords=[(130.81,196,246.94,329.63),(110,164.81,220,293.66),(87.31,174.61,220,261.63),(98,146.83,196,293.66)]
    for i in range(sr*32):
        t=i/sr; section=int(t/8); u=t%8; chord=chords[section]
        env=min(1,u/1.5,(8-u)/1.6)
        tones=sum(math.sin(tau*f*t+.15*math.sin(t*.5+j))*(1+.1*math.sin(t*.6+j)) for j,f in enumerate(chord))
        arp=t%1.0; f=chord[(int(t)*3+section)%4]*2
        bell=math.sin(tau*f*arp+.3*math.sin(tau*f*2*arp))*math.exp(-4*arp)*min(1,arp*60)
        yield env*(tones*.040+bell*.05)
write("night_signal",pad(),True)
