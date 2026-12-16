"""Erzeugt die vorberechneten Gewebeschichten von Stil F. Benötigt NumPy und Pillow."""
from pathlib import Path
import math
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/zellteile"
GAP = 8  # Abstand zwischen Gewebe- und Akzentblatt in teile.png
SIZE = 112
COLS = 16
PARTS = """acid capsomer chitin chloro cilia claw crown cryo ecto efflux electro endospore eye faltenkraftwerk fin flagellum genesis golgi harpoon injector jet lance lyso magma mirror mito mitosis mouth needle nucleus peroxi plasmid pseudopod pulsvakuole ribosome rtase schubgeissel sichelkiefer slime spike spikeprot spore sporentrichter stinger tentacle toxin twin vacuole virion wall widerhakendorn zyto""".split()
MOVE = set("cilia fin flagellum jet pseudopod schubgeissel twin".split())
EXTERNAL = MOVE | set("claw harpoon injector lance mouth needle sichelkiefer spike spikeprot spore sporentrichter stinger tentacle toxin virion widerhakendorn".split())
ACTIVE = EXTERNAL | set("acid cryo electro eye faltenkraftwerk magma pulsvakuole".split())
sin, cos, exp = np.sin, np.cos, np.exp


def clamp(a):
    return np.clip(a, 0, 1)


def smooth(lo, hi, x):
    u = clamp((x-lo)/(hi-lo))
    return u*u*(3-2*u)


def ellipse(x, y, rx, ry):
    return (np.hypot(x/rx, y/ry)-1)*min(rx, ry)


def segment(x, y, ax, ay, bx, by, r1, r2):
    dx, dy = bx-ax, by-ay
    u = clamp(((x-ax)*dx+(y-ay)*dy)/max(dx*dx+dy*dy,.0001))
    return np.hypot(x-ax-dx*u,y-ay-dy*u)-(r1+(r2-r1)*u)


def tile(name, frame):
    ext = name in EXTERNAL
    scale = 30 if ext else 54
    y, x = (np.indices((SIZE,SIZE))+.5)/scale
    x -= .63 if ext else SIZE/(2*scale)
    y -= SIZE/(2*scale)
    a = frame / 7
    t = frame * math.tau / 8
    d = np.full_like(x, 8.)
    relief = np.zeros_like(x)
    accent = np.full_like(x, .76)

    def add(shape):
        nonlocal d
        d = np.minimum(d,shape)

    def egg(cx, cy, rx, ry):
        add(ellipse(x-cx,y-cy,rx,ry))

    def branch(points):
        for start,end in zip(points,points[1:]):
            add(segment(x,y,*start[:2],*end[:2],start[2],end[2]))

    def vesicle(cx,cy,r):
        q = np.hypot(x-cx,y-cy)/r
        return .27*exp(-q*q*1.7)-.17*exp(-((q-.94)*4)**2)

    if ext:
        egg(-.13,0,.42,.31)
        if name in {"mouth","claw","sichelkiefer"}:
            length = {"mouth":1.85,"claw":1.72,"sichelkiefer":2.09}[name]
            u = clamp(x/length)
            arch = (.26+.39*sin(np.pi*u)-.055*u)*(1-.91*a*u)
            thick = .28*(1-u)**.76+.021
            for sign in (-1,1):
                if name=="claw" and sign==1:
                    arch2=arch*.52
                    cut=length*.64
                else:
                    arch2=arch+(.16*sin(np.pi*u) if name=="sichelkiefer" else 0)
                    cut=length
                delta=sign*y-arch2
                teeth=clamp(cos((x-.52)*13))**2*smooth(.28,.65,x)*(1-smooth(1.37,1.65,x))
                add(np.maximum(abs(delta)-thick-.11*teeth*(delta<0),np.maximum(-.18-x,x-cut)))
                relief+=.18*exp(-((delta+.05)/.045)**2)
        elif name in {"flagellum","twin","schubgeissel","tentacle","cilia","pseudopod","fin"}:
            if name=="cilia":
                for i in range(-2,3):
                    ang=i*.31
                    points=[]
                    for u in np.linspace(0,1,13):
                        length=1.28-.095*abs(i)
                        v=.19*u*sin(t+u*4+i*.62)
                        points.append((u*length*cos(ang)-v*sin(ang),u*length*sin(ang)+v*cos(ang)+i*.065,.075*(1-u)+.022))
                    branch(points)
            elif name=="fin":
                u=clamp(x/1.63)
                mid=-.22*sin(np.pi*u)+u*u*(.28+.09*sin(t))
                width=(1-u)*(.39+.28*sin(np.pi*u))+.023
                add(np.maximum(abs(y-mid)-width,np.maximum(-.1-x,x-1.63)))
                relief+=.19*(.5+.5*cos(x*15+(y-mid)*10))**4
            else:
                length={"flagellum":2.72,"twin":2.55,"schubgeissel":2.85,"tentacle":2.03+.52*a,"pseudopod":1.64+.12*sin(t)}[name]
                u=clamp(x/length)
                for sign in ((-1,1) if name=="twin" else (1,)):
                    mid=sign*(.39*sin(u*6-t+2*a)*u+(.11 if name=="twin" else 0))
                    rad=(1-u)**1.17*({"schubgeissel":.31,"pseudopod":.43,"tentacle":.33}.get(name,.21))+.025
                    if name=="pseudopod":
                        rad+=.16*exp(-((u-.75)/.22)**2)
                    add(np.hypot(np.maximum.reduce([-.16-x,x-length,np.zeros_like(x)]),y-mid)-rad)
                    relief+=.16*exp(-((y-mid)/.052)**2)
                    if name=="tentacle":
                        relief+=.16*cos(u*33)*exp(-((y-mid+.11)/.09)**2)
        elif name in {"spike","lance","harpoon","widerhakendorn","needle","stinger","injector","spikeprot"}:
            length={"spike":1.6,"lance":2.5,"harpoon":2.18,"widerhakendorn":2.14,"needle":1.94,"stinger":1.71,"injector":2.04,"spikeprot":1.26}[name]+.33*a
            u=clamp(x/length)
            mid=(.21 if name=="stinger" else .075)*sin(u*3.8)
            rad=(1-u)**1.42*(.33 if name in {"lance","spike"} else .21)+.014
            add(np.maximum.reduce([abs(y-mid)-rad,-.2-x,x-length]))
            relief+=.26*exp(-((y-mid+.035)/.047)**2)
            if name in {"harpoon","widerhakendorn"}:
                for u0 in ([.76] if name=="harpoon" else [.45,.65,.82]):
                    for sign in [-1,1]:
                        branch([(u0*length,.06+sign*.035,.105),((u0-.14)*length,.04+sign*.29,.012)])
            if name in {"stinger","needle","injector","spikeprot"}:
                cx=.45 if name!="spikeprot" else length*.85
                egg(cx,0,.39,.27 if name!="injector" else .34)
                relief+=vesicle(cx,-.02,.18)
                if name=="injector":
                    relief+=.18*cos(x*25)*exp(-((x-.46)/.37)**4)
                if name=="spikeprot":
                    egg(cx-.03,.21,.17,.13)
                    egg(cx+.07,-.19,.15,.17)
        else:
            length={"toxin":1.07,"spore":1.48,"sporentrichter":1.58,"virion":1.31,"jet":1.45}[name]
            u=clamp(x/length)
            rad=.17+.23*exp(-((u-.43)/.34)**2)
            if name in {"sporentrichter","jet"}:
                rad=.20+(.32+.045*sin(t))*u**1.8
            rad*=1+.17*a*sin(np.pi*u)
            add(np.maximum.reduce([abs(y)-rad,-.19-x,x-length]))
            egg(length,0,.115,float(rad[0,-1]))
            relief-=.46*exp(-((x-length-.026)/.075)**2-(y/(.14 if name=="toxin" else .26))**2)
            if name=="jet":
                relief+=.13*cos(x*13+2*sin(4*y))
            else:
                for px,py,r in [(.33,-.08,.14),(.59,.12,.12),(.75,-.09,.105)]:
                    relief+=vesicle(px*length,py,r)
            if name=="virion":
                relief+=.17*cos(y*18)*cos(x*17)
        accent=smooth(-.04,.83,x)*(.76 if name in MOVE else .91)
    else:
        ang=np.arctan2(y,x)
        radius=np.hypot(x,y)
        if name in {"mito","faltenkraftwerk","chloro","golgi","electro"}:
            yy=y+.105*sin(x*3.2)
            if name=="golgi":
                for i in range(-2,3):
                    length=.68-.07*abs(i)
                    add(np.maximum(abs(yy-i*.135-.11*x*x)-.056,abs(x)-length))
                egg(.69,-.23,.09,.08)
            else:
                freq={"mito":17,"faltenkraftwerk":22,"chloro":13,"electro":24}[name]
                add(ellipse(x,yy,.81,.37+.04*a))
                folds=cos(x*freq+(2.2*sin(yy*6) if name!="chloro" else .25*cos(yy*16)))
                relief+=.23*folds*exp(-((yy/.30)**4))
                if name=="faltenkraftwerk":
                    relief+=.24*smooth((x+.72)/1.44-.08,(x+.72)/1.44+.08,a)
                if name=="electro":
                    relief+=.14*a*cos(radius*21)
        elif name in {"chitin","mirror","wall","capsomer","endospore","ecto","slime"}:
            n={"capsomer":6,"chitin":5,"wall":6,"mirror":4,"endospore":2,"ecto":3,"slime":5}[name]
            width=.67+.09*cos(n*ang)+.035*sin(3*ang)
            if name in {"chitin","wall","mirror","capsomer"}:
                width=.66/np.cos((ang+np.pi/n)%(2*np.pi/n)-np.pi/n)
            e=radius/width
            add((e-1)*.65)
            if name=="chitin":
                relief+=.19*cos((x+.48*y*y)*18)*(.6+.4*cos(2*ang))
            elif name in {"mirror","capsomer","wall"}:
                relief+=.17*cos(n*ang)*smooth(.04,.5,radius)+.16*exp(-((e-.77)/.07)**2)
            else:
                relief+=.15*cos(e*(22 if name=="endospore" else 12)+.6*sin(3*ang))*e
        elif name in {"plasmid","zyto","rtase","crown","cryo","efflux"}:
            if name=="plasmid":
                add(abs(radius-(.49+.12*sin(2*ang)+.08*cos(3*ang)))-.09)
                relief+=.17*cos(ang*16)
            elif name=="zyto":
                for i in range(6):
                    a0=i*np.pi/3
                    branch([(0,0,.17),(.69*cos(a0),.69*sin(a0),.046)])
                    egg(.63*cos(a0),.63*sin(a0),.10,.10)
            elif name=="rtase":
                egg(-.21,-.12,.44,.38)
                egg(.24,.18,.39,.30)
                add(segment(x,y,-.55,.34,.49,-.40,.07,.07))
                relief+=.17*cos(17*x+12*y)
            elif name=="efflux":
                for sign in [-1,1]:
                    add(ellipse(x,y-sign*(.18+.16*x*x),.64,.13))
                relief+=.16*cos(x*17)
            else:
                for i in range(7 if name=="crown" else 5):
                    a0=i*2.39996; l=(.55+.23*cos(i*2))*(1+.18*a)
                    branch([(0,0,.24),(l*cos(a0),l*sin(a0),.018)])
                egg(0,0,.36,.33)
                relief+=.18*cos(ang*6)
        else:
            sizes={"eye":(.73,.48),"mitosis":(.69,.46),"ribosome":(.57,.45),"vacuole":(.68,.56),"pulsvakuole":(.70,.61),"nucleus":(.86,.78)}
            rx,ry=sizes.get(name,(.58,.53))
            if name=="mitosis":
                egg(-.31,-.08,.41,.42); egg(.30,.09,.40,.39)
            elif name=="ribosome":
                egg(-.15,-.13,.53,.34); egg(.15,.16,.42,.30)
            else:
                add(ellipse(x,y,rx*(1+.07*a),ry*(1+.11*a))-.032*sin(3*ang))
            if name in {"vacuole","acid","lyso","peroxi","ribosome","mitosis","genesis","nucleus"}:
                count={"vacuole":2,"acid":7,"lyso":5,"peroxi":3,"ribosome":4,"mitosis":2,"genesis":8,"nucleus":3}[name]
                for i in range(count):
                    theta=i*2.399+count*.83; dist=.31 if count!=2 else .28
                    relief+=vesicle(dist*cos(theta),dist*sin(theta),.09+.025*(i%3))
            if name in {"pulsvakuole","genesis","eye","magma","nucleus"}:
                relief+=.18*cos(radius*(26 if name=="pulsvakuole" else 15)-3*a+(.95*sin(3*ang) if name=="magma" else 0))
            if name=="eye":
                relief-=.52*exp(-(x/.10)**2-(y/.26)**2)
            if name=="magma":
                relief+=.24*exp(-(sin(x*8+1.6*sin(y*8))/.27)**2)
        accent=clamp(.65+.25*relief)
    # Weiches Streiflicht und marmorierte Plasmatextur über der gewölbten Oberfläche.
    plasma=sin(9*x+2.2*sin(5*y+sin(7*x))+.9*cos(9*y))
    edge=exp(-abs(d+.036)*29)
    bulk=clamp(-d/.23)
    height=np.sqrt(bulk)*(.89+.07*plasma)+relief*.28
    gy,gx=np.gradient(height)
    light=clamp(.51-scale*(.21*gx+.31*gy))
    value=clamp(.24+.27*bulk+.32*light+.20*edge+.095*plasma+relief*.68)
    cover=1-smooth(-.023,.024,d)
    alpha=cover*(.82+.14*bulk)+.27*exp(-np.maximum(d,0)*26)*(1-cover)
    alpha*=1-smooth(.09,.17,d)
    if ext:
        alpha*=smooth(-.54,-.22,x)
    def image(v,opacity):
        return Image.fromarray((255*clamp(np.stack([v*.97,v,v*1.015,opacity],axis=2))).astype('uint8'))
    return image(clamp(.12+value),alpha),image(value,alpha*accent)


def main():
    total=sum(8 if n in ACTIVE else 1 for n in PARTS)
    sheets=[Image.new('RGBA',(SIZE*COLS,SIZE*math.ceil(total/COLS))) for _ in range(2)]
    index=0
    for name in PARTS:
        for frame in range(8 if name in ACTIVE else 1):
            for sheet,img in zip(sheets,tile(name,frame)):
                sheet.paste(img,((index%COLS)*SIZE,(index//COLS)*SIZE))
            index+=1
    OUT.mkdir(exist_ok=True)
    # Gewebe oben, Akzente darunter in EINER Textur (mit transparentem Abstand gegen
    # Farbsaum beim Filtern): so fasst Godot alle Teile einer Zelle zu einem Draw-Call zusammen.
    w,h=sheets[0].size
    teile=Image.new('RGBA',(w,h*2+GAP))
    teile.paste(sheets[0],(0,0))
    teile.paste(sheets[1],(0,h+GAP))
    teile.save(OUT/'teile.png')


if __name__=="__main__":
    main()
