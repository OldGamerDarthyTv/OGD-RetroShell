import numpy as np
from PIL import Image, ImageFilter
W,H=3840,2160
y,x=np.mgrid[0:H,0:W].astype(np.float32); xs=x/W; ys=y/H
def bg(c1,c2,glow,gx=0.7,gy=0.35,gs=1.5):
    t=(xs*0.55+ys*0.45)[...,None]
    base=np.array(c1,np.float32)*(1-t)+np.array(c2,np.float32)*t
    r=np.sqrt(((xs-gx)*1.6)**2+(ys-gy)**2); g=np.clip(1-r*gs,0,1)[...,None]**1.5
    return base*(1-g)+np.array(glow,np.float32)*g
def sheets(img,specs,edge_col,edge_a):
    out=img.copy()
    for (off,amp,freq,ph,c1,c2,a) in specs:
        curve=off+amp*np.sin(xs*freq*np.pi+ph)+amp*0.35*np.sin(xs*freq*2.3*np.pi+ph*1.9)
        d=(ys-curve)*H/40.0                          # pixels/40 -> soft edge ~40px
        m=np.clip(0.5+d,0,1)                         # filled below the curve
        fade=np.clip(1-(ys-curve)/0.55,0,1)          # sheet fades out downwards
        t=np.clip(xs,0,1)[...,None]
        col=np.array(c1,np.float32)*(1-t)+np.array(c2,np.float32)*t
        al=(m*fade*a)[...,None]
        out=out*(1-al)+col*al
        e=np.exp(-((ys-curve)*H/6.0)**2)[...,None]*edge_a   # thin luminous edge
        out=out*(1-e)+np.array(edge_col,np.float32)*e
    return out
def fan(img,center,colors,n,r0,r1,spread,start,a,edge_col,edge_a):
    out=img.copy(); cx,cy=center
    dx=(x-cx*W); dy=(y-cy*H); ang=np.arctan2(dy,dx); rad=np.sqrt(dx*dx+dy*dy)/H
    for i in range(n):
        a0=start+i*spread/n; half=spread/n*0.75
        da=np.angle(np.exp(1j*(ang-a0)))
        shape=np.clip(1-np.abs(da)/half,0,1)**0.6*(rad>r0)*np.clip((r1*(0.75+0.25*np.cos(i*1.7))-rad)*H/30,0,1)
        t=np.clip((rad-r0)/(r1-r0),0,1)[...,None]
        c1,c2=colors[i%len(colors)]
        col=np.array(c1,np.float32)*(1-t)+np.array(c2,np.float32)*t
        al=(shape*a)[...,None]; out=out*(1-al)+col*al
        e=np.exp(-(np.abs(da)-half*0.98)**2/(0.0006))*(rad>r0)*(rad<r1)
        out=out*(1-(e*edge_a)[...,None])+np.array(edge_col,np.float32)*(e*edge_a)[...,None]
    return out
def save(arr,name):
    n=np.random.default_rng(1).normal(0,1.4,(H,W,1)).astype(np.float32)
    im=Image.fromarray(np.clip(arr+n,0,255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))
    im.save(name,quality=93,subsampling=0); im.resize((480,270),Image.LANCZOS).save('thumb-'+name.replace('.jpg','.png'))
# ONDE
L=[(0.42,0.07,1.2,0.3,(130,190,245),(0,120,215),0.55),(0.55,0.06,1.5,2.1,(0,120,215),(0,84,166),0.55),(0.68,0.05,1.0,4.0,(0,84,166),(0,60,140),0.6),(0.80,0.04,1.8,1.0,(0,60,140),(10,40,100),0.65)]
save(sheets(bg((246,249,253),(222,235,250),(255,255,255)),L,(255,255,255),0.55),'OGD-Onde-chiaro.jpg')
D=[(0.42,0.07,1.2,0.3,(0,90,180),(30,150,240),0.55),(0.55,0.06,1.5,2.1,(0,70,150),(0,120,215),0.55),(0.68,0.05,1.0,4.0,(0,45,110),(0,84,166),0.6),(0.80,0.04,1.8,1.0,(5,25,70),(0,55,130),0.7)]
save(sheets(bg((4,10,24),(8,22,50),(0,60,130)),D,(120,200,255),0.5),'OGD-Onde-scuro.jpg')
# AURORA
LA=[(0.38,0.10,0.9,1.0,(150,220,240),(120,150,240),0.45),(0.52,0.08,1.1,3.0,(0,178,200),(0,120,215),0.45),(0.66,0.07,0.8,5.0,(110,90,220),(0,120,215),0.5),(0.80,0.05,1.3,2.0,(0,84,166),(60,60,160),0.55)]
save(sheets(bg((247,250,253),(230,236,252),(255,255,255),0.3,0.3),LA,(255,255,255),0.5),'OGD-Aurora-chiaro.jpg')
DA=[(0.38,0.10,0.9,1.0,(0,150,170),(60,70,190),0.5),(0.52,0.08,1.1,3.0,(0,120,160),(0,90,190),0.5),(0.66,0.07,0.8,5.0,(80,50,170),(0,80,170),0.55),(0.80,0.05,1.3,2.0,(10,30,90),(40,25,100),0.7)]
save(sheets(bg((6,8,24),(16,16,48),(40,30,110),0.3,0.3),DA,(140,230,255),0.45),'OGD-Aurora-scuro.jpg')
# VENTAGLIO (flat fan, original)
LC=[((200,228,250),(0,120,215)),((160,205,245),(0,84,166)),((220,236,252),(40,150,235)),((180,215,248),(0,100,190))]
save(fan(bg((246,249,253),(226,236,250),(255,255,255),0.75,0.5),(1.02,0.62),LC,9,0.05,0.95,np.pi*0.9,np.pi*0.72,0.6,(255,255,255),0.6),'OGD-Ventaglio-chiaro.jpg')
DC=[((0,60,130),(30,150,240)),((0,45,110),(0,120,215)),((0,80,160),(90,180,245)),((0,50,120),(0,100,200))]
save(fan(bg((4,10,24),(8,20,46),(0,50,110),0.75,0.5),(1.02,0.62),DC,9,0.05,0.95,np.pi*0.9,np.pi*0.72,0.6,(120,200,255),0.45),'OGD-Ventaglio-scuro.jpg')
print('ok')
import numpy as np
from PIL import Image, ImageFilter
# (usa le funzioni di genera-wallpaper.py)
def horizon(img,cx,cy,R,fill1,fill2,rim,rim_a,glow_a):
    out=img.copy()
    d=np.sqrt(((x-cx*W)/H)**2+((y-cy*H)/H)**2)
    inside=np.clip((R-d)*H/6,0,1)
    t=np.clip((R-d)/0.35,0,1)[...,None]
    col=np.array(fill1,np.float32)*(1-t)+np.array(fill2,np.float32)*t
    out=out*(1-inside[...,None])+col*inside[...,None]
    rimm=np.exp(-((d-R)*H/5)**2)[...,None]*rim_a
    halo=np.exp(-np.clip(d-R,0,None)/0.06)[...,None]*glow_a*(d>R)[...,None]
    out=out*(1-rimm)+np.array(rim,np.float32)*rimm
    out=out*(1-halo)+np.array(rim,np.float32)*halo
    return out
save(horizon(bg((246,249,253),(228,238,251),(255,255,255),0.5,0.4),0.5,2.05,1.35,(40,150,235),(0,70,160),(255,255,255),0.9,0.55),'OGD-Orizzonte-chiaro.jpg')
save(horizon(bg((3,8,20),(6,16,38),(0,40,90),0.5,0.45),0.5,2.05,1.35,(0,90,190),(0,30,80),(120,200,255),0.85,0.45),'OGD-Orizzonte-scuro.jpg')
