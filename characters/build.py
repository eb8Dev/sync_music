"""Every character in Sync Music, drawn and animated in one place.

    python3 characters/build.py path/to/sync-music-web/src/lib/characters.json

writes characters/scene.rml (open it with the Rive CLI to preview or edit a copy) and
assets/characters.json, which the app plays with lib/brand/character.dart. The web site keeps its own
copy of the same file in src/lib/characters.json.
"""
import json, math, os, re
import xml.etree.ElementTree as ET
HERE = os.path.dirname(os.path.abspath(__file__))
out=[];n=[100]
def nid(): n[0]+=1; return f"0:{n[0]}"
def w(s): out.append(s)
X,Y,ROT,SX,SY,OP=13,14,15,16,17,18
EIO=(.42,0,.58,1); OUT=(.16,.8,.3,1); IN=(.6,0,.85,.35); BACK=(.3,1.5,.5,1); LIN=None
def key(frame,val,ease):
    if ease is None: return f'<KeyFrameDouble value="{val:g}" frame="{frame}" interpolationType="linear"/>'
    if ease=='hold': return f'<KeyFrameDouble value="{val:g}" frame="{frame}" interpolationType="hold"/>'
    a,b,c,d=ease
    return f'<KeyFrameDouble value="{val:g}" frame="{frame}" interpolationType="cubic"><CubicEaseInterpolator x1="{a}" y1="{b}" x2="{c}" y2="{d}"/></KeyFrameDouble>'
def anim(name,aid,dur,loop,tracks):
    w(f'<LinearAnimation fps="60" duration="{dur}" loopValue="{loop}" name="{name}" id="{aid}">')
    objs={}
    for (o,p),ks in tracks.items(): objs.setdefault(o,[]).append((p,ks))
    for o,ps in objs.items():
        w(f'<KeyedObject objectId="{o}">')
        for p,ks in ps: w(f'<KeyedProperty propertyKey="{p}">'+''.join(key(*k) for k in ks)+'</KeyedProperty>')
        w('</KeyedObject>')
    w('</LinearAnimation>')
def cond(vm,prop,val):
    return f'<TransitionViewModelCondition opValue="equal"><TransitionPropertyViewModelComparator><BindablePropertyNumber><DataBindContext sourcePathIds="{vm}-{prop}" propertyKey="636"/></BindablePropertyNumber></TransitionPropertyViewModelComparator><TransitionValueNumberComparator value="{val}"/></TransitionViewModelCondition>'
def trans(to,inner='',**a):
    at=' '.join(f'{k}="{v}"' for k,v in a.items())
    return f'<StateTransition stateToId="{to}" {at}>{inner}</StateTransition>'
fill=lambda c:f'<Fill name="Fill"><SolidColor colorValue="{c}" name="Color"/></Fill>'

# ───────────── Duo
INK,BLUE,PINK,LIME,PALE='FF150A26','FF3BA0FF','FFFF5C97','FFB9E53C','FFF7F2FF'
VM,VI,MOOD='0:20','0:21','0:22'
w('<Rive version="1" kind="fragment">')
w('<!-- The two notes from the app icon, alive. Beam = body, stems = legs, note heads = feet. -->')
w(f'<Artboard defaultStateMachineId="0:3" viewModelId="{VM}" viewModelInstanceId="{VI}" clip="false" styleId="0:5" width="480" height="360" name="Duo" id="0:2"><LayoutComponentStyle name="Style" id="0:5"/>')
ids={}
def note(pre,name,x,color):
    I={k:nid() for k in('root','beam','legL','legR','face','eyes','smile','open')}; ids[pre]=I
    w(f'<Node x="{x}" y="310" name="{name}" id="{I["root"]}">')
    w(f'<Node x="8" y="-146" name="{name} body" id="{I["beam"]}">')
    w(f'<Node x="1" y="0" name="{name} face" id="{I["face"]}">')
    w(f'<Node y="-5" rotation="-0.2" name="Eyes" id="{I["eyes"]}">')
    for ex in(-19,19): w(f'<Shape x="{ex}" name="Eye"><Ellipse width="12" height="17" name="Path"/>{fill(INK)}</Shape>')
    w('</Node>')
    w(f'<Shape x="3" y="11" rotation="-0.2" name="Smile" id="{I["smile"]}"><PointsPath name="Path"><CubicDetachedVertex x="-8" y="0" inRotation="0" inDistance="0" outRotation="1.1" outDistance="7"/><CubicDetachedVertex x="8" y="0" inRotation="2.04" inDistance="7" outRotation="0" outDistance="0"/></PointsPath><Stroke thickness="4" cap="round" name="Line"><SolidColor colorValue="{INK}" name="Color"/></Stroke></Shape>')
    w(f'<Shape x="3" y="13" rotation="-0.2" scaleX="0" scaleY="0" name="Open mouth" id="{I["open"]}"><Ellipse width="18" height="15" name="Path"/>{fill(INK)}</Shape>')
    w('</Node>')
    w(f'<Shape name="Beam"><PointsPath isClosed="true" name="Path"><StraightVertex x="-54" y="-21" radius="13"/><StraightVertex x="54" y="-43" radius="13"/><StraightVertex x="54" y="21" radius="4"/><StraightVertex x="-54" y="43" radius="4"/></PointsPath>{fill(color)}</Shape>')
    w('</Node>')
    for k,px,py,L in(('legL',-36,-128,106),('legR',52,-148,126)):
        w(f'<Node x="{px}" y="{py}" name="{name} {"left" if k=="legL" else "right"} leg" id="{I[k]}">')
        w(f'<Shape x="0" y="{L/2:g}" name="Stem"><Rectangle width="16" height="{L}" originX="0.5" originY="0.5" name="Path"/>{fill(color)}</Shape>')
        w(f'<Shape x="-22" y="{L}" rotation="-0.36" name="Foot"><Ellipse width="62" height="44" name="Path"/>{fill(color)}</Shape></Node>')
    w('</Node>')
# sparks + zzz on top
trim=nid(); zs=[nid() for _ in range(3)]
w('<Shape x="240" y="96" name="Sparks"><!-- one trim draws every ray out and away together -->')
for i in range(12):
    a=i/12*2*math.pi+.13; r0,r1=(46,104) if i%2 else (46,84)
    w(f'<PointsPath name="Ray {i+1}"><StraightVertex x="{r0*math.cos(a):.2f}" y="{r0*math.sin(a):.2f}"/><StraightVertex x="{r1*math.cos(a):.2f}" y="{r1*math.sin(a):.2f}"/></PointsPath>')
w(f'<Stroke thickness="9" cap="butt" name="Line"><SolidColor colorValue="{LIME}" name="Color"/><TrimPath start="0" end="0" modeValue="synchronized" name="Burst" id="{trim}"/></Stroke></Shape>')
for i,z in enumerate(zs):
    w(f'<Shape x="246" y="150" opacity="0" name="Z {i+1}" id="{z}"><PointsPath name="Path"><StraightVertex x="-9" y="-10"/><StraightVertex x="9" y="-10"/><StraightVertex x="-9" y="10"/><StraightVertex x="9" y="10"/></PointsPath><Stroke thickness="5.5" cap="round" join="round" name="Line"><SolidColor colorValue="{PALE}" name="Color"/></Stroke></Shape>')
note('b','Blue',166,BLUE); note('p','Pink',338,PINK)

HOME={'b':166,'p':338}
def base():
    t={}
    for p in 'bp':
        I=ids[p]
        for (o,k),v in {('root',X):HOME[p],('root',Y):310,('root',ROT):0,('root',SX):1,('root',SY):1,('beam',Y):-146,('beam',ROT):0,('legL',ROT):0,('legR',ROT):0,('face',X):1,('face',Y):0,('eyes',SY):1,('smile',SX):1,('open',SX):0,('open',SY):0}.items(): t[(I[o],k)]=[(0,v,LIN)]
    t[(trim,114)]=[(0,0,LIN)]; t[(trim,115)]=[(0,0,LIN)]
    for z in zs: t[(z,OP)]=[(0,0,LIN)]; t[(z,X)]=[(0,246,LIN)]; t[(z,Y)]=[(0,150,LIN)]; t[(z,SX)]=[(0,1,LIN)]; t[(z,SY)]=[(0,1,LIN)]
    return t
def blink(*fr):
    ks=[(0,1,'hold')]
    for f in fr: ks+=[(f,1,EIO),(f+4,.08,EIO),(f+9,1,'hold')]
    return ks
A={'wait':'0:30','dance':'0:31','sync':'0:32','sleep':'0:33'}
def machine():
    w('<StateMachine name="Main" id="0:3"><StateMachineLayer name="Mood" id="0:4"><AnyState x="160" y="-160"/><ExitState x="420" y="-160"/>')
    S={'wait':'0:40','dance':'0:41','sync':'0:42','sleep':'0:43','after':'0:44'}; val={'wait':0,'dance':1,'sync':2,'sleep':3}
    pos={'wait':(180,0),'dance':(460,0),'sync':(180,180),'after':(460,180),'sleep':(740,90)}
    w('<EntryState>'+''.join(trans(S[k],cond(VM,MOOD,v)) for k,v in list(val.items())[1:])+trans(S['wait'])+'</EntryState>')
    for s in S:
        x,y=pos[s]; w(f'<AnimationState x="{x}" y="{y}" animationId="{A["dance" if s=="after" else s]}" reset="true" id="{S[s]}">')
        for k,v in val.items():
            if k==s or (s=='after' and k=='sync'): continue
            w(trans(S[k],cond(VM,MOOD,v),duration=180 if k=='sync' else 420,enableEarlyExit="true",interpolationType="cubic").replace('</StateTransition>','<CubicEaseInterpolator x1="0.3" y1="0" x2="0.2" y2="1"/></StateTransition>'))
        if s=='sync': w(trans(S['after'],duration=160,enableExitTime="true",exitTimeIsPercetange="true",exitTime=100))
        w('</AnimationState>')
    w('</StateMachineLayer></StateMachine>')
machine()

# waiting: blue on its own, tapping a foot and looking for company
t=base(); B,P=ids['b'],ids['p']
t[(B['root'],X)]=[(0,255,LIN)]; t[(P['root'],X)]=[(0,372,LIN)]; t[(P['root'],SX)]=[(0,0,LIN)]; t[(P['root'],SY)]=[(0,0,LIN)]
tap=[(0,0,'hold')]
for f in(12,42,72,102): tap+=[(f,0,OUT),(f+9,-.2,IN),(f+17,0,'hold')]
t[(B['legR'],ROT)]=tap+[(300,0,LIN)]
dip=[(0,-146,'hold')]
for f in(12,42,72,102): dip+=[(f,-146,OUT),(f+9,-149,IN),(f+17,-144,OUT),(f+26,-146,'hold')]
t[(B['beam'],Y)]=dip+[(196,-146,EIO),(222,-151,EIO),(252,-141,EIO),(300,-146,LIN)]
t[(B['beam'],ROT)]=[(0,0,EIO),(20,-.05,'hold'),(130,-.05,EIO),(152,.07,'hold'),(196,.07,EIO),(222,0,LIN)]
t[(B['face'],X)]=[(0,1,EIO),(18,-9,'hold'),(130,-9,EIO),(152,11,'hold'),(196,11,EIO),(222,1,'hold'),(300,1,LIN)]
t[(B['face'],Y)]=[(0,0,EIO),(18,1,'hold'),(130,1,EIO),(141,-4,EIO),(152,-3,'hold'),(196,-3,EIO),(222,-3,EIO),(252,3,EIO),(300,0,LIN)]
t[(B['eyes'],SY)]=blink(60,132,226); t[(B['smile'],SX)]=[(0,.7,LIN)]
WAIT=t

# dancing: 120 bpm, four beats
t=base()
for p,first in(('b','legL'),('p','legR')):
    I=ids[p]; other='legR' if first=='legL' else 'legL'; sgn=1 if p=='b' else -1
    y=[];sy=[];sx=[];rot=[];bro=[];byy=[]
    for b in range(4):
        f=b*30; y+=[(f,310,'hold'),(f+5,310,OUT),(f+17,284,IN)]
        sy+=[(f,.9,OUT),(f+7,1.05,EIO),(f+17,1,EIO),(f+25,1.03,IN)]; sx+=[(f,1.07,OUT),(f+7,.97,EIO),(f+17,1,EIO),(f+25,.98,IN)]
        s=(1 if b%2==0 else -1)*sgn; rot+=[(f,0,OUT),(f+16,.1*s,IN)]; bro+=[(f+4,.07*s,EIO)]
    end=lambda ks,v:ks+[(120,v,LIN)]
    t[(I['root'],Y)]=end(y,310); t[(I['root'],SY)]=end(sy,.9); t[(I['root'],SX)]=end(sx,1.07); t[(I['root'],ROT)]=end(rot,0)
    bro=[(0,0,OUT)]+bro+[(120,0,LIN)]; t[(I['beam'],ROT)]=bro
    def kicks(beats,amt):
        ks=[(0,0,'hold')]
        for b in beats: f=b*30; ks+=[(f+4,0,OUT),(f+17,amt,IN),(f+30,0,'hold')]
        return ks
    t[(I['legL'],ROT)]=kicks((0,2) if first=='legL' else (1,3),.34); t[(I['legR'],ROT)]=kicks((1,3) if first=='legL' else (0,2),-.34)
    t[(I['smile'],SX)]=[(0,0,LIN)]; t[(I['open'],SX)]=[(0,1,LIN)]
    t[(I['open'],SY)]=[k for b in range(4) for k in((b*30,.55,OUT),(b*30+15,1.05,IN))]+[(120,.55,LIN)]
    t[(I['eyes'],SY)]=blink(70 if p=='b' else 40)
    t[(I['face'],X)]=[(0,1+5*sgn,EIO),(60,1-1*sgn,EIO),(120,1+5*sgn,LIN)]
DANCE=t

# synced: crouch, leap, bump at the top, land as one
t=base()
for p in 'bp':
    I=ids[p]; g=1 if p=='b' else -1; h=HOME[p]; bump=h+(16*g)
    t[(I['root'],X)]=[(0,h,EIO),(14,h-14*g,OUT),(36,bump,IN),(58,h,LIN)]
    t[(I['root'],Y)]=[(0,310,EIO),(15,310,OUT),(36,216,IN),(56,310,'hold'),(66,310,OUT),(74,298,IN),(82,310,LIN)]
    t[(I['root'],SY)]=[(0,1,EIO),(14,.76,OUT),(22,1.14,EIO),(35,1,IN),(38,.95,OUT),(50,1.08,IN),(58,.78,OUT),(68,1.06,EIO),(80,.97,EIO),(90,1,LIN)]
    t[(I['root'],SX)]=[(0,1,EIO),(14,1.16,OUT),(22,.9,EIO),(35,1,IN),(38,1.06,OUT),(50,.95,IN),(58,1.15,OUT),(68,.96,EIO),(80,1.02,EIO),(90,1,LIN)]
    t[(I['root'],ROT)]=[(0,0,EIO),(14,-.12*g,OUT),(36,.13*g,IN),(57,0,LIN)]
    t[(I['legL'],ROT)]=[(0,0,'hold'),(16,0,OUT),(36,.4,IN),(56,0,LIN)]; t[(I['legR'],ROT)]=[(0,0,'hold'),(16,0,OUT),(36,-.4,IN),(56,0,LIN)]
    t[(I['smile'],SX)]=[(0,1,'hold'),(16,0,LIN)]; t[(I['open'],SX)]=[(0,0,'hold'),(16,.8,OUT),(34,1.15,EIO),(60,1,LIN)]; t[(I['open'],SY)]=[(0,0,'hold'),(16,.6,OUT),(34,1.25,EIO),(60,.8,LIN)]
    t[(I['eyes'],SY)]=[(0,1,EIO),(13,.5,OUT),(22,1.12,IN),(34,.16,'hold'),(48,.16,EIO),(56,1,LIN)]
    t[(I['face'],X)]=[(0,1,EIO),(16,1+9*g,LIN)]; t[(I['face'],Y)]=[(0,0,EIO),(14,5,OUT),(26,-6,EIO),(60,0,LIN)]
t[(trim,115)]=[(0,0,'hold'),(35,0,OUT),(48,1,LIN)]; t[(trim,114)]=[(0,0,'hold'),(39,0,OUT),(60,1,LIN)]
SYNC=t

# asleep: sat down, leaning on each other
t=base()
for p in 'bp':
    I=ids[p]; g=1 if p=='b' else -1
    t[(I['root'],X)]=[(0,(186 if p=='b' else 316),LIN)]; t[(I['root'],Y)]=[(0,310,LIN)]
    t[(I['legL'],ROT)]=[(0,-.03 if p=='b' else .22,LIN)]; t[(I['legR'],ROT)]=[(0,-.2 if p=='b' else .05,LIN)]
    lo,hi=(.98,1.03); t[(I['root'],ROT)]=[(0,.05*g,LIN)]
    t[(I['beam'],Y)]=[(0,-136,EIO),(90,-143,EIO),(180,-136,LIN)]; t[(I['beam'],ROT)]=[(0,.1*g,EIO),(90,.07*g,EIO),(180,.1*g,LIN)]
    t[(I['eyes'],SY)]=[(0,.14,LIN)]; t[(I['smile'],SX)]=[(0,0,LIN)]; t[(I['face'],Y)]=[(0,5,LIN)]
    t[(I['open'],SX)]=[(0,.45,EIO),(90,.6,EIO),(180,.45,LIN)]; t[(I['open'],SY)]=[(0,.4,EIO),(90,.75,EIO),(180,.4,LIN)]
for i,z in enumerate(zs):
    o=i*60  # each z is the same path, a third of the loop apart
    def cyc(fn):
        fr=sorted({0,180}|{(o+k)%180 for k in(0,20,45,70,100,130,160,179)}); return [(f,fn(((f-o)%180)/180),'hold' if (f-o)%180==179 else LIN) for f in fr]
    fade=lambda u:0 if u<.02 or u>.985 else min(1,u/.12,(1-u)/.3)
    t[(z,OP)]=cyc(fade); t[(z,Y)]=cyc(lambda u:112-84*u); t[(z,X)]=cyc(lambda u:250+34*u+9*math.sin(u*7)); s=cyc(lambda u:.55+.75*u); t[(z,SX)]=s; t[(z,SY)]=s
SLEEP=t
anim('Waiting',A['wait'],300,'loop',WAIT); anim('Dancing',A['dance'],120,'loop',DANCE); anim('Synced',A['sync'],92,'oneShot',SYNC); anim('Asleep',A['sleep'],180,'loop',SLEEP)
w('</Artboard>')
w(f'<!-- mood: 0 waiting, 1 dancing, 2 synced (leap, then dance), 3 asleep -->\n<ViewModel defaultInstanceId="{VI}" name="Duo" id="{VM}"><ViewModelPropertyNumber name="mood" id="{MOOD}"/><ViewModelInstance exports="true" name="Default" id="{VI}"><ViewModelInstanceNumber propertyValue="0" viewModelPropertyId="{MOOD}"/></ViewModelInstance></ViewModel>')

# ───────────── Loop
LV,LI=nid(),nid(); pr={k:nid() for k in('mood','kick','thickness','a','b','closed')}
ab,sm=nid(),nid(); no={k:nid() for k in('slow','busy','kick','ring','hA','hB','tA','tB','style')}
bind=lambda p,k:f'<DataBindContext sourcePathIds="{LV}-{pr[p]}" propertyKey="{k}"/>'
sol=lambda p,c:f'<SolidColor colorValue="{c}" name="Color">{bind(p,37)}</SolidColor>'
w(f'<!-- The loop: two arrows that chase each other and close into one ring. Three nested spins, so changing speed never jumps. -->\n<Artboard x="560" defaultStateMachineId="{sm}" viewModelId="{LV}" viewModelInstanceId="{LI}" isComponent="true" clip="false" styleId="{no["style"]}" width="240" height="240" name="Loop" id="{ab}"><LayoutComponentStyle name="Style" id="{no["style"]}"/>')
w(f'<Node x="120" y="120" name="Slow spin" id="{no["slow"]}"><Node name="Busy spin" id="{no["busy"]}"><Node name="Kick" id="{no["kick"]}">')
R=92
w(f'<Shape opacity="0" name="Ring" id="{no["ring"]}"><Ellipse width="{2*R}" height="{2*R}" name="Path"/><Stroke thickness="24" name="Line">{bind("thickness",47)}{sol("closed",LIME)}</Stroke></Shape>')
gap=.30
for i,(c,h,tr,col) in enumerate((('a','hA','tA',PINK),('b','hB','tB',BLUE))):
    w(f'<Node rotation="{i*math.pi:.7g}" name="Arrow {c}">')
    ang=math.pi-gap-.36
    w(f'<Shape x="{R*math.cos(ang):.4f}" y="{R*math.sin(ang):.4f}" rotation="{ang:.6f}" name="Head spot"><PointsPath isClosed="true" name="Path"><StraightVertex x="-28" y="-1.5"/><StraightVertex x="0" y="46"/><StraightVertex x="28" y="-1.5"/></PointsPath><Fill name="Fill">{sol(c,col)}</Fill></Shape>'.replace('name="Head spot"',f'name="Head" id="{no[h]}"'))
    # half ring drawn as an open arc starting at angle 0
    k=4/3*math.tan(math.pi/8)*R
    w(f'<Shape name="Arc"><PointsPath name="Path"><CubicDetachedVertex x="{R}" y="0" outRotation="1.5707963" outDistance="{k:.4f}"/><CubicMirroredVertex x="0" y="{R}" rotation="3.1415927" distance="{k:.4f}"/><CubicDetachedVertex x="{-R}" y="0" inRotation="1.5707963" inDistance="{k:.4f}"/></PointsPath><Stroke thickness="24" name="Line">{bind("thickness",47)}{sol(c,col)}<TrimPath start="0" end="{ang/math.pi:.5f}" name="Close" id="{no[tr]}"/></Stroke></Shape></Node>')
w('</Node></Node></Node>')
an={k:nid() for k in('slow','rest','busy','krest','kick','open','close')}
def layer(name,body): w(f'<StateMachineLayer name="{name}"><AnyState x="160" y="-140"/><ExitState x="420" y="-140"/>{body}</StateMachineLayer>')
w(f'<StateMachine name="Main" id="{sm}">')
s=nid(); layer('Drift',f'<EntryState>{trans(s)}</EntryState><AnimationState x="180" animationId="{an["slow"]}" id="{s}"/>')
r,b,b2=nid(),nid(),nid()
layer('Busy',f'<EntryState>{trans(r)}</EntryState><AnimationState x="180" animationId="{an["rest"]}" id="{r}">{trans(b,cond(LV,pr["mood"],1))}</AnimationState><AnimationState x="440" animationId="{an["busy"]}" reset="true" id="{b}">'+''.join(trans(r,cond(LV,pr["mood"],v),enableExitTime="true",exitTimeIsPercetange="true",exitTime=100) for v in(0,2))+'</AnimationState>')
r2,k2=nid(),nid()
tc=f'<TransitionViewModelCondition opValue="equal"><TransitionPropertyViewModelComparator><BindablePropertyTrigger><DataBindContext sourcePathIds="{LV}-{pr["kick"]}" propertyKey="686"/></BindablePropertyTrigger></TransitionPropertyViewModelComparator><TransitionValueTriggerComparator/></TransitionViewModelCondition>'
layer('Kick',f'<EntryState>{trans(r2)}</EntryState><AnimationState x="180" animationId="{an["krest"]}" id="{r2}">{trans(k2,tc)}</AnimationState><AnimationState x="440" animationId="{an["kick"]}" reset="true" id="{k2}">{trans(r2,enableExitTime="true",exitTimeIsPercetange="true",exitTime=100)}</AnimationState>')
o,c=nid(),nid()
layer('Close',f'<EntryState>{trans(c,cond(LV,pr["mood"],2))}{trans(o)}</EntryState><AnimationState x="180" animationId="{an["open"]}" id="{o}">{trans(c,cond(LV,pr["mood"],2),duration=60)}</AnimationState><AnimationState x="440" animationId="{an["close"]}" reset="true" id="{c}">'+''.join(trans(o,cond(LV,pr["mood"],v),duration=320,enableEarlyExit="true") for v in(0,1))+'</AnimationState>')
w('</StateMachine>')
T=2*math.pi; e0=ang/math.pi
anim('Drift',an['slow'],1080,'loop',{(no['slow'],ROT):[(0,-.5,LIN),(1080,T-.5,LIN)]})
anim('Rest',an['rest'],1,'oneShot',{(no['busy'],ROT):[(0,0,LIN)]})
anim('Busy',an['busy'],66,'loop',{(no['busy'],ROT):[(0,0,(.55,.28,.45,.72)),(66,T,LIN)]})
anim('Kick rest',an['krest'],1,'oneShot',{(no['kick'],ROT):[(0,0,LIN)],(no['kick'],SX):[(0,1,LIN)],(no['kick'],SY):[(0,1,LIN)]})
pop=[(0,1,OUT),(9,1.08,EIO),(30,.985,EIO),(46,1,LIN)]
anim('Kick',an['kick'],80,'oneShot',{(no['kick'],ROT):[(0,0,(.12,.62,.2,1)),(80,T,LIN)],(no['kick'],SX):pop,(no['kick'],SY):pop})
def cl(sc,tr,op,z): return {(no['hA'],SX):sc,(no['hA'],SY):sc,(no['hB'],SX):sc,(no['hB'],SY):sc,(no['tA'],115):tr,(no['tB'],115):tr,(no['ring'],OP):op,(no['ring'],SX):z,(no['ring'],SY):z}
anim('Open',an['open'],1,'oneShot',cl([(0,1,LIN)],[(0,e0,LIN)],[(0,0,LIN)],[(0,1,LIN)]))
anim('Closed',an['close'],60,'oneShot',cl([(0,1,EIO),(13,0,LIN)],[(0,e0,EIO),(18,1.004,LIN)],[(0,0,'hold'),(15,0,OUT),(24,1,LIN)],[(0,1,'hold'),(16,1,OUT),(26,1.07,EIO),(42,.985,EIO),(58,1,LIN)]))
w(f'</Artboard><ComponentAsset artboardId="{ab}" name="Loop"/>')
ty={'mood':'Number','kick':'Trigger','thickness':'Number','a':'Color','b':'Color','closed':'Color'}
v={'mood':0,'kick':0,'thickness':24,'a':PINK,'b':BLUE,'closed':LIME}
w(f'<!-- mood: 0 idle, 1 busy, 2 synced. Fire kick when someone joins. -->\n<ViewModel defaultInstanceId="{LI}" name="Loop" id="{LV}">'+''.join(f'<ViewModelProperty{ty[k]} name="{ {"a":"colorA","b":"colorB","closed":"colorClosed"}.get(k,k) }" id="{pr[k]}"/>'for k in ty)+f'<ViewModelInstance exports="true" name="Default" id="{LI}">'+''.join(f'<ViewModelInstance{ty[k]} propertyValue="{v[k]}" viewModelPropertyId="{pr[k]}"/>'for k in ty)+'</ViewModelInstance></ViewModel>')
# ───────────── Avatars: twelve characters on one rig
P_,I_,K=PALE,INK,(4/3*math.tan(math.pi/8))
def col(c): return f'<SolidColor colorValue="{c}" name="Color"/>'
def paint(f=None,st=None,sw=0,cap='round'):
    r=''
    if st: r+=f'<Stroke thickness="{sw}" cap="{cap}" join="round" name="Line">{col(st)}</Stroke>'
    if f: r+=f'<Fill name="Fill">{col(f)}</Fill>'
    return r
class G:  # one shape; `stick` puts it in the pale sticker outline too
    def __init__(s,geo,f=None,st=None,sw=0,x=0,y=0,r=0,stick=False,op=1,name='Shape',cap='round'): s.__dict__.update(locals())
    def xml(s,outline=False):
        if outline: p=paint(P_ if s.f else None,P_,(s.sw if s.st else 0)+13)
        else: p=paint(s.f,s.st,s.sw,s.cap)
        o=f' opacity="{s.op}"' if s.op!=1 and not outline else ''
        return f'<Shape x="{s.x}" y="{s.y}" rotation="{s.r}"{o} name="{s.name}">{s.geo}{p}</Shape>'
def el(w_,h): return f'<Ellipse width="{w_}" height="{h}" name="Path"/>'
def rc(w_,h,r): return f'<Rectangle width="{w_}" height="{h}" originX="0.5" originY="0.5" linkCornerRadius="true" cornerRadiusTL="{r}" name="Path"/>'
def poly(pts,r=0,closed=True): return f'<PointsPath isClosed="{str(closed).lower()}" name="Path">'+''.join(f'<StraightVertex x="{x}" y="{y}" radius="{r}"/>' for x,y in pts)+'</PointsPath>'
def bez(d):  # absolute M/C/L/Z
    t=re.findall(r'[MCLZ]|-?[\d.]+',d); v=[];i=0;closed=False
    while i<len(t):
        c=t[i];i+=1
        if c in'ML': v.append([(float(t[i]),float(t[i+1])),None,None]);i+=2
        elif c=='C':
            q=[float(z) for z in t[i:i+6]];i+=6
            v[-1][2]=(q[0],q[1]); v.append([(q[4],q[5]),(q[2],q[3]),None])
        else: closed=True
    if closed and math.dist(v[0][0],v[-1][0])<.01: v[0][1]=v[-1][1]; v.pop()
    r=''
    for p,a,b in v:
        def h(q): return (0,0) if q is None else (math.atan2(q[1]-p[1],q[0]-p[0]),math.dist(q,p))
        (ir,il),(or_,ol)=h(a),h(b)
        r+=f'<CubicDetachedVertex x="{p[0]:g}" y="{p[1]:g}" inRotation="{ir:.4f}" inDistance="{il:.3f}" outRotation="{or_:.4f}" outDistance="{ol:.3f}"/>'
    return f'<PointsPath isClosed="{str(closed).lower()}" name="Path">{r}</PointsPath>'
def mirror(*g): return [x for q in g for x in(q(-1),q(1))]
eye=lambda x=20,y=-5,wd=13,h=19,c=I_: [G(el(wd,h),c,x=s*x,y=y,name='Eye') for s in(-1,1)]
cheeks=lambda x=36,y=12,c='FFFF5C97',op=.45: [G(el(17,10),c,x=s*x,y=y,op=op,name='Cheek') for s in(-1,1)]
smile=lambda w_=10,d=8: G(bez(f'M {-w_} 0 C {-w_*.5} {d} {w_*.5} {d} {w_} 0'),None,I_,4.5,name='Smile')
blob='M 0 -58 C 38 -58 60 -34 60 4 C 60 42 38 58 0 58 C -38 58 -60 42 -60 4 C -60 -34 -38 -58 0 -58 Z'
GREEN,LEAF='FF52D273','FF3FBF5F'
CAST=[ # emoji, name, front acc (pivot, shapes), face dict, body shapes, back acc
('Beat','🎧',dict(front=((0,-58),[G(rc(24,44,11),LIME,x=s*61,y=60,stick=True,name='Cup') for s in(-1,1)]+[G(bez('M -61 44 C -61 -26 61 -26 61 44'),None,I_,10,stick=True,name='Band')]),eyes=eye(),extra=cheeks(c='FFD0225F'),body=[G(bez(blob),PINK,stick=True,name='Body')])),
('Frog','🐸',dict(eyes=[G(el(13,15),I_,x=s*29,y=-38,name='Pupil') for s in(-1,1)]+[G(el(28,28),P_,x=s*29,y=-38,name='Eyeball') for s in(-1,1)],mouth=8,smile=smile(20,14),extra=cheeks(42,8,'FF2C9E4C',.6),body=[G(bez('M 0 -34 C 44 -34 66 -14 66 14 C 66 44 42 58 0 58 C -42 58 -66 44 -66 14 C -66 -14 -44 -34 0 -34 Z'),GREEN,stick=True,name='Body')]+[G(el(44,44),GREEN,x=s*29,y=-38,stick=True,name='Eye bump') for s in(-1,1)])),
('Glitch','👾',dict(back=((0,-46),[G(el(16,16),LIME,x=s*34,y=-32,stick=True,name='Bulb') for s in(-1,1)]+[G(bez(f'M {s*16} 6 C {s*18} -14 {s*26} -22 {s*34} -32'),None,'FF7C55E0',7,stick=True,name='Antenna') for s in(-1,1)]),eyes=eye(27,-8,12,16)+[G(el(15,20),I_,y=-17,name='Eye')],mouth=13,smile=smile(9,7),extra=cheeks(40,8,'FF7C55E0',.8),body=[G(bez('M 0 -54 C 40 -54 62 -30 62 6 C 62 30 60 44 56 52 C 52 60 40 60 36 52 C 33 46 24 46 20 52 C 14 60 -14 60 -20 52 C -24 46 -33 46 -36 52 C -40 60 -52 60 -56 52 C -60 44 -62 30 -62 6 C -62 -30 -40 -54 0 -54 Z'),'FFA982FF',stick=True,name='Body')])),
('Tiger','🐯',dict(eyes=eye(22,-6,13,18),mouth=22,smile=smile(9,6),extra=[G(bez('M -7 0 C -7 -5 7 -5 7 0 C 7 4 2 8 0 8 C -2 8 -7 4 -7 0 Z'),I_,y=11,name='Nose')]+[G(el(46,30),'FFFFE9CF',y=23,name='Muzzle')]+[G(poly([(0,-16),(0,-2)],0,False),None,I_,7,x=x,y=y,r=r,name='Stripe') for x,y,r in((0,-36,0),(-17,-33,-.25),(17,-33,.25))]+[G(poly([(0,0),(-15*s,yy)],0,False),None,I_,6.5,x=s*58,y=y,name='Stripe') for s in(-1,1) for y,yy in((2,2),(17,0))],body=[G(bez(blob),'FFFF9A3D',stick=True,name='Body')]+[G(el(20,20),'FFFFC9D6',x=s*43,y=-47,name='Inner ear') for s in(-1,1)]+[G(el(42,42),'FFFF9A3D',x=s*43,y=-46,stick=True,name='Ear') for s in(-1,1)]),),
('Mango','🥭',dict(back=((6,-50),[G(bez('M 2 -6 C 10 -34 38 -36 46 -26 C 38 -8 20 0 2 -6 Z'),LEAF,stick=True,name='Leaf'),G(bez('M 0 8 C 0 -2 0 -8 4 -16'),None,'FF8A5A2B',8,stick=True,name='Stem')]),eyes=eye(20,0),mouth=22,extra=cheeks(37,17,'FFFF5C40',.7)+[G(bez('M 34 -46 C 58 -34 66 -8 60 14 C 48 6 32 -18 34 -46 Z'),'FFFF7A45',name='Blush')],body=[G(bez('M 8 -56 C 44 -58 66 -28 63 6 C 60 40 34 58 0 58 C -36 58 -62 42 -62 12 C -62 -18 -26 -54 8 -56 Z'),'FFFFB627',stick=True,name='Body')])),
('Cherry','🍒',dict(back=((0,-46),[G(bez('M 8 -30 C 22 -52 48 -48 54 -36 C 44 -20 24 -18 8 -30 Z'),LEAF,stick=True,name='Leaf'),G(bez('M 0 6 C -2 -12 2 -24 10 -36'),None,'FF2C9E4C',7,stick=True,name='Stem')]),eyes=eye(19,-2,14,20),mouth=19,extra=[G(bez('M -38 -18 C -36 -30 -28 -38 -18 -41'),None,'FFFF9DB0',7,name='Shine')]+cheeks(37,14,'FFFFA0B4',.6),body=[G(bez('M 0 -44 C 12 -54 34 -52 48 -36 C 66 -14 62 26 40 46 C 24 60 -24 60 -40 46 C -62 26 -66 -14 -48 -36 C -34 -52 -12 -54 0 -44 Z'),'FFF2304F',stick=True,name='Body')])),
('Blaze','🔥',dict(eyes=eye(17,12,12,18),mouth=31,smile=smile(8,7),extra=[G(bez('M 0 -14 C 22 0 38 14 37 32 C 36 50 20 57 0 57 C -20 57 -36 50 -37 32 C -38 14 -20 6 0 -14 Z'),'FFFFC93C',name='Core')],back=((0,30),[G(bez('M 6 -96 C 14 -70 40 -60 54 -30 C 68 0 60 29 0 29 C -60 29 -68 0 -56 -26 C -50 -38 -42 -44 -40 -58 C -28 -52 -24 -46 -20 -40 C -8 -54 -2 -74 6 -96 Z'),'FFFF6A2B',stick=True,name='Flame')]),body=[])),
('Chill','😎',dict(front=((0,-8),[G(bez('M -52 -9 L 52 -9 L 50 4 C 47 20 16 22 8 2 L -8 2 C -16 22 -47 20 -50 4 Z'),I_,name='Shades'),]),shine=True,eyes=[],mouth=25,smile=G(bez('M -12 2 C -3 9 8 7 14 -4'),None,I_,4.5,name='Smirk'),extra=[],body=[G(bez(blob),'FFFFC93C',stick=True,name='Body')])),
('Disco','🪩',dict(eyes=eye(19,-3,13,19),mouth=20,extra=cheeks(36,13)+[G(poly([(0,-9),(2.5,-2.5),(9,0),(2.5,2.5),(0,9),(-2.5,2.5),(-9,0),(-2.5,-2.5)]),'FFFFFFFF',x=x,y=y,name='Glint') for x,y in((-34,-32),(40,-20))]+[G(rc(17,13,3),c,x=x,y=y,r=r,name='Tile') for x,y,r,c in((-12,-42,-.08,LIME),(14,-42,.08,PINK),(-46,-10,-.1,'FFFFB627'),(48,2,.1,BLUE),(-30,38,.12,BLUE),(28,40,-.12,LIME),(0,46,0,'FFA982FF'),(36,-32,.16,'FFA982FF'))],body=[G(el(118,118),'FFCDBDF2',stick=True,name='Ball')],back=((0,-58),[G(rc(20,14,4),'FF7C55E0',y=-4,stick=True,name='Cap')]))),
('Boo','👻',dict(eyes=eye(18,-12,16,24),mouth=16,smile=smile(7,6),extra=cheeks(35,8,PINK,.6),body=[G(bez('M 0 -62 C 36 -62 54 -38 54 -4 L 54 46 C 54 60 40 62 36 50 C 32 40 22 40 18 50 C 13 62 -13 62 -18 50 C -22 40 -32 40 -36 50 C -40 62 -54 60 -54 46 L -54 -4 C -54 -38 -36 -62 0 -62 Z'),'FFDCD0F7',stick=True,name='Body')],back=((0,10),[G(el(26,20),'FFDCD0F7',x=s*58,y=6,r=-.5*s,stick=True,name='Hand') for s in(-1,1)]))),
('Bolt','🤖',dict(eyes=eye(18,-10,13,18,LIME),mouth=11,smile=G(bez('M -10 0 C -5 7 5 7 10 0'),None,LIME,4.5,name='Smile'),openc=LIME,extra=[G(rc(86,58,20),I_,y=-3,name='Screen')]+[G(rc(12,6,3),'FF1A9C88',x=x,y=42,name='Vent') for x in(-18,0,18)],body=[G(rc(116,106,30),'FF35D6BE',y=5,stick=True,name='Body')],back=((0,-44),[G(el(19,19),PINK,y=-34,stick=True,name='Bulb'),G(poly([(0,6),(0,-26)],0,False),None,'FF1A9C88',8,stick=True,name='Antenna')]))),
('Slay','🧢',dict(front=((0,-22),[G(rc(20,9,4),P_,y=-14,name='Badge'),G(bez('M -58 6 C -58 -34 -34 -48 0 -48 C 34 -48 58 -34 58 6 C 34 0 -34 0 -58 6 Z'),'FFFF5C97',stick=True,name='Dome'),G(bez('M 34 -6 C 58 -10 84 -4 86 8 C 80 16 54 12 40 8 Z'),'FFD0225F',stick=True,name='Brim')]),eyes=eye(19,4,13,17),lids=True,mouth=24,smile=G(bez('M -11 1 C -3 8 7 6 12 -3'),None,I_,4.5,name='Smirk'),extra=cheeks(37,16,'FF1A9C88',.7),body=[G(bez(blob),'FF35D6BE',stick=True,name='Body')])),
# ── Earned ones. Keep them after the twelve: older faces are matched to one of the first twelve.
('Axo','🦎',dict(back=((0,-6),[G(bez(f'M {s*44} {y} C {s*62} {y-6+d} {s*78} {y-8+d*2} {s*86} {y-10+d*3}'),None,'FFD0225F',9,stick=True,name='Gill') for s in(-1,1) for y,d in((-22,-6),(-4,-1),(14,4))]+[G(el(15,15),PINK,x=s*86,y=y,stick=True,name='Tip') for s in(-1,1) for y in(-50,-17,16)]),eyes=eye(30,-6,13,17),mouth=9,smile=smile(16,11),extra=cheeks(42,10,'FFFF5C97',.6)+[G(el(9,7),'FFFF8FB6',x=x,y=y,name='Freckle') for x,y in((-9,-38),(8,-43),(20,-34))],body=[G(bez('M 0 -50 C 42 -50 64 -28 64 6 C 64 42 40 58 0 58 C -40 58 -64 42 -64 6 C -64 -28 -42 -50 0 -50 Z'),'FFFFC2D6',stick=True,name='Body')])),
('Comet','☄️',dict(eyes=eye(17,8,13,18),mouth=28,smile=smile(9,7),extra=cheeks(33,24,'FFFF5C97',.6)+[G(el(w_,h),'FF2B7FD6',x=x,y=y,op=.55,name='Crater') for x,y,w_,h in((-26,-14,17,14),(24,-20,11,9),(4,46,16,8))],body=[G(el(98,98),BLUE,y=10,stick=True,name='Rock')],back=((0,-6),[G(bez('M -20 -20 C -10 -52 14 -78 40 -92 C 32 -70 34 -56 40 -44 Z'),'FFFFFFFF',name='Tail core'),G(bez('M -46 -6 C -40 -56 -6 -88 28 -108 C 24 -92 26 -84 30 -76 C 44 -88 58 -94 74 -98 C 62 -78 60 -62 60 -44 C 58 -26 54 -8 46 6 Z'),'FFFFB627',stick=True,name='Tail')]))),
('Luna','🌙',dict(front=((0,0),[G(poly([(0,-13),(3.5,-3.5),(13,0),(3.5,3.5),(0,13),(-3.5,3.5),(-13,0),(-3.5,-3.5)],1),'FFFFB627',x=46,y=-40,stick=True,name='Star')]),eyes=[G(el(13,18),I_,x=x,y=0,name='Eye') for x in(-30,2)],mouth=20,smile=G(bez('M -21 0 C -17 6 -11 6 -7 0'),None,I_,4.5,name='Smile'),extra=[G(el(16,10),PINK,x=x,y=11,op=.55,name='Cheek') for x in(-47,17)]+[G(el(w_,h),'FFD9C46A',x=x,y=y,op=.8,name='Crater') for x,y,w_,h in((-30,-30,14,11),(-14,42,17,11),(16,46,9,7))],body=[G(bez('M 16 -60 C -28 -66 -62 -38 -62 0 C -62 38 -34 60 4 58 C 32 57 52 42 60 20 C 44 30 30 24 25 8 C 18 -14 26 -34 44 -46 C 38 -54 28 -58 16 -60 Z'),'FFFFE79A',stick=True,name='Moon')])),
('Uni','🦄',dict(front=((0,-50),[G(poly([(-6,-22),(9,-28)],0,False),None,'FFFF9D2E',4,name='Ridge'),G(poly([(-9,-8),(12,-13)],0,False),None,'FFFF9D2E',4,name='Ridge'),G(poly([(-13,4),(3,-46),(14,4)],3),'FFFFB627',stick=True,name='Horn')]),eyes=eye(22,-4),mouth=24,smile=smile(9,6),extra=cheeks(40,12,'FFFF5C97',.6)+[G(el(5,6),'FFB49BE0',x=s*8,y=14,name='Nostril') for s in(-1,1)]+[G(el(50,32),'FFE9DEFF',y=22,name='Muzzle')],body=[G(bez(blob),'FFFFFFFF',stick=True,name='Body')]+[G(bez(f'M {s*30} -44 C {s*30} -66 {s*42} -76 {s*52} -72 C {s*56} -58 {s*52} -44 {s*46} -34 Z'),'FFE9DEFF',stick=True,name='Ear') for s in(-1,1)],back=((40,-30),[G(el(d,d),c,x=x,y=y,stick=True,name='Mane') for x,y,d,c in((4,-14,34,PINK),(20,8,34,BLUE),(25,34,32,LIME),(20,60,28,'FFA982FF'))]))),
('Spark','🎆',dict(back=((0,0),[G(poly([(q*math.cos(i*math.pi/9-math.pi/2),q*math.sin(i*math.pi/9-math.pi/2)) for i in range(18) for q in((82 if i%2==0 else 64),)],4),'FFFFB627',stick=True,name='Burst')]+[G(el(13,13),c,x=88*math.cos(a),y=88*math.sin(a),stick=True,name='Dot') for a,c in((-2.45,PINK),(-1.92,LIME),(-1.22,BLUE),(-.7,'FFA982FF'))]),front=((0,-40),[G(el(17,17),PINK,y=-55,stick=True,name='Pompom'),G(poly([(-17,-8),(-8,-28)],0,False),None,LIME,6,name='Stripe'),G(poly([(-2,-4),(9,-26)],0,False),None,LIME,6,name='Stripe'),G(poly([(-27,0),(0,-52),(27,0)],5),'FFA982FF',stick=True,name='Party hat')]),eyes=eye(18,2,13,19),mouth=23,extra=cheeks(34,19,'FFFF5C97',.65),body=[G(el(108,104),'FFFFE79A',y=4,stick=True,name='Body')])),
]
# What it takes: friends you brought, weeks in a row with a party, or a song together as that year began.
EARNED={'Axo':('friends',1),'Comet':('weeks',2),'Luna':('weeks',4),'Uni':('friends',5),'Spark':('newYear',2027)}
# ── Dances. Each is a pose for every moment b (in beats, 120 bpm) of a four-beat loop, so nobody moves
# quite like anybody else but everyone lands on the same beat. x, y (up is minus), r, sx, sy move the
# body, fx, fy the face, m opens the mouth and a swings hats, leaves and tails.
S_=math.sin; PI=math.pi
frac=lambda b:b%1
arc=lambda u:4*u*(1-u)                                     # up and down again
def land(u): return max(0,1-u/.28)+max(0,1-(1-u)/.14)*.7   # squashed just after and before touching down
full=lambda c:math.copysign(max(abs(c),.3),c)            # turning sideways, but never paper-thin
def ease(u): u=max(0,min(1,u)); return u*u*(3-2*u)
def snap(b,poses,quick=.22):                               # hit a pose, hold it
    n=len(poses); u=b%n; i=int(u); a,z=poses[i-1],poses[i]; return a+(z-a)*ease((u-i)/quick)
def bounce(b,h,q=1): u=frac(b); return dict(y=-h*arc(u),sy=1-.13*q*land(u),sx=1+.08*q*land(u))
def d_beat(b):   # deep DJ nod, two to each side
    n=arc(frac(b))**.7; return dict(y=9-9*n,sy=.9+.1*n,sx=1.06-.06*n,r=snap(b/2,[-.13,.13],.3),fy=7-9*n,fx=snap(b/2,[-6,6],.3),m=1-n*.6)
def d_frog(b):   # crouch for a beat, then leap
    u=(b%2)/2; j=max(0,(u-.3)/.7); c=ease(u/.3)*(1-ease((u-.3)/.08)); s=-1 if int(b/2)%2 else 1
    return dict(y=-40*arc(j),sy=1-.2*c-.1*land(j)*(j==0)+.12*arc(j)*(1-j),sx=1+.15*c-.06*arc(j),r=.16*s*S_(PI*j),fy=5*c-5*arc(j),m=.3+.9*arc(j))
def d_glitch(b): # marches sideways like the old arcade, half a beat a step
    i=int(b*2)%8; x=[-15,-8,0,8,15,8,0,-8][i]; k=frac(b*2)<.14; return dict(x=x+(5 if k else 0),y=-7 if i%2 else 0,r=.09 if i%2 else -.09,sx=1.14 if k else 1,sy=.92 if k else 1,m=.9 if i%2 else .4,a=.2 if i%2 else -.2)
def d_tiger(b):  # prowls low, then pounces on four
    if b<3: q=b/3; return dict(x=-20*S_(PI*2*q),r=.13*math.cos(PI*2*q)-.13*(1-q)-.13*q,sy=.94+.03*S_(PI*2*b),sx=1.03,fx=-8*S_(PI*2*q),y=2,m=.35)
    u=b-3; return dict(y=2-34*arc(u),r=.2*S_(PI*2*u),sy=.94+.16*arc(u),sx=1.03-.08*arc(u),fy=-4*arc(u),m=.35+.9*arc(u))
def d_mango(b):  # rolls on its belly
    t=.42*S_(PI*b/1); return dict(x=30*t,r=t,y=3*abs(S_(PI*b)),sy=.98,sx=1.02,fx=10*t,m=.5+.4*abs(S_(PI*b)),a=-.7*t)
def d_cherry(b): # quick double hops, wagging
    u=frac(b*2); return dict(y=-12*arc(u),sy=1-.1*land(u),sx=1+.07*land(u),r=.12*S_(PI*b),fx=5*S_(PI*b),m=.4+.6*arc(u),a=.28*S_(PI*2*b))
def d_blaze(b):  # flickers up tall
    f=.5+.5*S_(PI*2*b-1.2); return dict(sy=.92+.2*f+.03*S_(PI*6*b),sx=1.06-.12*f,x=5*S_(PI*b),r=.05*S_(PI*3*b),fy=-5*f,m=.35+.7*f,a=.08*S_(PI*5*b))
def d_chill(b):  # hardly moves. That's the point
    n=arc(frac(b/2)); return dict(r=.13*S_(PI*b/2),x=6*S_(PI*b/2),y=2-3*n,sy=.985+.02*n,fx=5*S_(PI*b/2),fy=2-3*n,m=0)
def d_disco(b):  # strikes a pose each beat, spins on four
    if b<3: v=snap(b,[.2,-.2,.24,0]) if b>=1 else .2*ease(b/.22); return dict(r=v,x=-55*v,y=-5*arc(frac(b)),m=.8)
    u=b-3; w_=.24*(1-ease(u/.2)); return dict(sx=full(math.cos(2*PI*ease(u))),y=-16*arc(u),r=w_,x=-55*w_,m=1)
def d_boo(b):    # never touches the ground
    t=PI*b/2; return dict(x=14*S_(t),y=-16+8*S_(2*t),r=.12*math.cos(t),sy=1+.05*S_(2*t+1),sx=1-.04*S_(2*t+1),fx=6*math.cos(t),m=.5+.3*S_(2*t),a=.3*S_(2*t))
def d_bolt(b):   # the robot
    r=snap(b*2,[0,.2,.2,0,-.2,-.2,.0,0],.3); return dict(r=r,x=snap(b*2,[0,10,10,10,-10,-10,-10,0],.3),y=snap(b*2,[0,0,-9,0,0,-9,0,-9],.3),fx=snap(b,[0,8,0,-8],.15),m=snap(b*2,[1,.2],.2))
def d_slay(b):   # two steps left, two steps right
    u=frac(b); side=snap(b,[-7,-16,7,16],.45); return dict(x=side,y=-9*arc(u),sy=1-.1*land(u),sx=1+.06*land(u),r=side*-.009,fx=side*.4,m=.25,a=.1*S_(PI*b))
def d_axo(b):    # swims on the spot
    return dict(r=.13*S_(PI*2*b),x=7*S_(PI*2*b-.9),y=-5+4*S_(PI*b),sx=1+.03*S_(PI*2*b),fx=5*S_(PI*2*b-1.4),m=.5+.35*S_(PI*b),a=.16*S_(PI*4*b))
def d_comet(b):  # swings through a wide arc
    t=PI*b/2; return dict(x=24*S_(t),y=-22*S_(t)**2,r=.3*S_(t),sy=1+.06*abs(math.cos(t)),sx=1-.05*abs(math.cos(t)),fx=8*math.cos(t),m=.4+.6*abs(S_(t)),a=-.22*math.cos(t))
def d_luna(b):   # rocks like a cradle
    t=PI*b/2; return dict(r=.32*S_(t),x=17*S_(t),y=4*S_(t)**2,sy=1+.02*S_(2*t),fx=4*S_(t),m=.4+.2*S_(2*t),a=.4*S_(t+.6))
def d_uni(b):    # prances, and tosses the horn
    u=frac(b); s=-1 if int(b)%2 else 1; return dict(y=-20*arc(u),r=.2*S_(2*PI*u)*(1 if s>0 else .6),x=9*s*math.cos(PI*u)*-1,sy=1-.12*land(u)+.05*arc(u),sx=1+.08*land(u),fy=-4*S_(2*PI*u),m=.4+.6*arc(u),a=.14*S_(2*PI*u))
def d_spark(b):  # goes off on every beat, twice as big on four
    u=frac(b); big=2 if b>=3 else 1; p_=math.exp(-u*5)*(1-math.exp(-u*40)); k=1+.1*big*p_; return dict(sx=k,sy=k,y=-(5+13*(big-1))*arc(u),r=.07*S_(PI*b),m=.3+.8*p_,a=.12*S_(PI*b))
DANCES=dict(Beat=d_beat,Frog=d_frog,Glitch=d_glitch,Tiger=d_tiger,Mango=d_mango,Cherry=d_cherry,Blaze=d_blaze,Chill=d_chill,Disco=d_disco,Boo=d_boo,Bolt=d_bolt,Slay=d_slay,Axo=d_axo,Comet=d_comet,Luna=d_luna,Uni=d_uni,Spark=d_spark)
def slim(pts,tol):  # drop keys a straight line already passes through
    if len(pts)<3: return pts
    (f0,v0),(f1,v1)=pts[0],pts[-1]; d,i=max((abs(v-(v0+(v1-v0)*(f-f0)/(f1-f0))),i) for i,(f,v) in enumerate(pts[1:-1],1))
    return [pts[0],pts[-1]] if d<=tol else slim(pts[:i+1],tol)[:-1]+slim(pts[i:],tol)
def traced(fn,frames,tol,step=2): return [(f,v,LIN) for f,v in slim([(f,round(fn(f),4)) for f in range(0,frames+1,step)],tol)]

# ── Jumps, when someone reacts. They move the root, over whatever the body is doing.
def h_hop(u): return dict()
def turn(a,cx=0,cy=-64):  # turn around the middle instead of the feet
    return dict(x=cx-(cx*math.cos(a)-cy*S_(a)),y=cy-(cx*S_(a)+cy*math.cos(a)),r=a)
def jump(u,h): return -h*arc(max(0,min(1,(u-.16)/.6)))
def squish(u): return .2*math.exp(-((u-.13)/.07)**2)+.16*math.exp(-((u-.8)/.06)**2)
def h_flip(u): t=turn(2*PI*ease((u-.18)/.56)); q=squish(u); return dict(x=t['x'],y=t['y']+jump(u,28),r=t['r'],sx=1+q*.7,sy=1-q)
def h_spin(u): q=squish(u); return dict(y=jump(u,22),sx=full(math.cos(4*PI*ease((u-.16)/.6)))*(1+q*.7),sy=1-q)
def h_shake(u): k=S_(PI*u); return dict(x=9*k*S_(u*44),r=.13*k*S_(u*44+1),sy=1+.06*k,sx=1-.04*k)
def h_grow(u): k=ease(u/.35)*(1-ease((u-.6)/.4)); return dict(sx=1+.26*k,sy=1+.26*k,r=.12*k*S_(u*24))
def h_stomp(u): i=min(2,int(u*3)); v=u*3-i; q=.16*land(v)*(u<1); return dict(y=-15*arc(v)*(u<1),r=(.13 if i%2 else -.13)*arc(v)*(u<1),sx=1+q*.6*(u>.05),sy=1-q*(u>.05))
JUMPS=dict(Frog=h_flip,Glitch=h_shake,Cherry=h_spin,Blaze=h_grow,Chill=h_spin,Disco=h_spin,Boo=h_grow,Bolt=h_stomp,Tiger=h_stomp,Axo=h_flip,Comet=h_flip,Luna=h_grow,Spark=h_grow,Slay=h_shake)

def avatar(ix,name,emoji,c):
    vm,vi,md,hy=nid(),nid(),nid(),nid(); ab,sm,sty=nid(),nid(),nid()
    N={k:nid() for k in('root','head','face','eyes','smile','open','front','back','front2','back2')}
    w(f'<!-- {name} -->\n<Artboard x="{560+(ix%4)*290}" y="{290+ix//4*290}" defaultStateMachineId="{sm}" viewModelId="{vm}" viewModelInstanceId="{vi}" isComponent="true" clip="false" styleId="{sty}" width="240" height="240" name="{name}" id="{ab}"><LayoutComponentStyle name="Style" id="{sty}"/>')
    w(f'<Node x="120" y="196" name="Root" id="{N["root"]}"><Node x="0" y="-60" name="Head" id="{N["head"]}">')
    def acc(k,k2,outline):
        if k not in c: return
        (px,py),sh=c[k]; sh=[g for g in sh if g.stick] if outline else sh
        w(f'<Node x="{px}" y="{py}" name="{k.title()}{" outline" if outline else ""}" id="{N[k2]}">'+''.join(g.xml(outline) for g in sh)+'</Node>')
    acc('front','front',False)
    my=c.get('mouth',17)
    w(f'<Node name="Face" id="{N["face"]}"><Node y="{-5}" name="Eyes" id="{N["eyes"]}">')
    for g in c['eyes']: g.y+=5; w(g.xml()); g.y-=5
    w('</Node>')
    sm_=c.get('smile') or smile(); w(sm_.xml().replace('x="0" y="0"',f'x="0" y="{my}"',1).replace('name="Smi',f'id="{N["smile"]}" name="Smi',1).replace('name="Smirk"','name="Smile"',1))
    w(f'<Shape y="{my+3}" scaleX="0" scaleY="0" name="Open mouth" id="{N["open"]}">{el(22,18)}{paint(c.get("openc",I_))}</Shape></Node>')
    for g in c['extra']+c['body']: w(g.xml())
    acc('back','back',False)
    for g in c['body']:
        if g.stick: w(g.xml(True))
    acc('front','front2',True); acc('back','back2',True)
    w('</Node></Node>')
    LX={'idle':nid(),'dance':nid(),'sleep':nid(),'hrest':nid(),'hype':nid()}
    si,sd,sz,hr,hh=(nid() for _ in range(5)); vals={si:0,sd:1,sz:3}
    w(f'<StateMachine name="Main" id="{sm}"><StateMachineLayer name="Mood"><AnyState x="160" y="-140"/><ExitState x="420" y="-140"/><EntryState>'+''.join(trans(s_,cond(vm,md,v_)) for s_,v_ in((sd,1),(sz,3)))+trans(si)+'</EntryState>')
    for q,(s_,a) in enumerate(((si,'idle'),(sd,'dance'),(sz,'sleep'))):
        w(f'<AnimationState x="{180+q*240}" animationId="{LX[a]}" id="{s_}">'+''.join(trans(o_,cond(vm,md,v_),duration=350,enableEarlyExit="true") for o_,v_ in vals.items() if o_!=s_)+'</AnimationState>')
    w('</StateMachineLayer>')
    tc=f'<TransitionViewModelCondition opValue="equal"><TransitionPropertyViewModelComparator><BindablePropertyTrigger><DataBindContext sourcePathIds="{vm}-{hy}" propertyKey="686"/></BindablePropertyTrigger></TransitionPropertyViewModelComparator><TransitionValueTriggerComparator/></TransitionViewModelCondition>'
    w(f'<StateMachineLayer name="Hype"><AnyState x="160" y="-140"/><ExitState x="420" y="-140"/><EntryState>{trans(hr)}</EntryState><AnimationState x="180" animationId="{LX["hrest"]}" id="{hr}">{trans(hh,tc)}</AnimationState><AnimationState x="440" animationId="{LX["hype"]}" reset="true" id="{hh}">{trans(hr,enableExitTime="true",exitTimeIsPercetange="true",exitTime=100)}</AnimationState></StateMachineLayer></StateMachine>')
    accs=[(N[k],s_) for k,s_ in(('front',1),('front2',1),('back',1),('back2',1)) if k.rstrip('2') in c]
    rest={('head',X):0,('head',Y):-60,('head',ROT):0,('head',SX):1,('head',SY):1,('face',X):0,('face',Y):0,('eyes',SY):1,('smile',SX):1,('open',SX):0,('open',SY):0}
    def B(): 
        t={(N[o_],k):[(0,v,LIN)] for (o_,k),v in rest.items()}
        for a,_ in accs: t[(a,ROT)]=[(0,0,LIN)]
        return t
    st=1 if name in('Chill','Disco') else 2  # calmer accessories on faces that would look broken
    wob=lambda t,ks,m=1: [t.__setitem__((a,ROT),[(f,v*m*(.0 if (name in('Chill','Beat','Bolt') and a in(N['front'],N['front2'])) else .45 if a in(N['front'],N['front2']) else 1),e) for f,v,e in ks]) for a,_ in accs]
    ph=ix*13%60
    t=B(); t[(N['head'],SY)]=[(0,1,EIO),(80,1.035,EIO),(160,1,EIO),(240,1.035,EIO),(320,1,LIN)]; t[(N['head'],SX)]=[(0,1,EIO),(80,.985,EIO),(160,1,EIO),(240,.985,EIO),(320,1,LIN)]
    t[(N['face'],X)]=[(0,0,'hold'),(70+ph,0,EIO),(82+ph,-7,'hold'),(130+ph,-7,EIO),(144+ph,7,'hold'),(200+ph,7,EIO),(214+ph,0,'hold'),(320,0,LIN)]
    t[(N['head'],ROT)]=[(0,0,EIO),(82+ph,-.05,'hold'),(130+ph,-.05,EIO),(150+ph,.05,'hold'),(200+ph,.05,EIO),(222+ph,0,'hold'),(320,0,LIN)]
    t[(N['eyes'],SY)]=blink(30+ph//2,133+ph,240+ph//2); wob(t,[(0,-.05,EIO),(80,.05,EIO),(160,-.05,EIO),(240,.05,EIO),(320,-.05,LIN)]); anim('Idle',LX['idle'],320,'loop',t)
    t=B(); D=DANCES[name]; at=lambda f,k,d:D((f/30)%4).get(k,d)
    for o_,p,k,d,add,tol in(('head',X,'x',0,0,.25),('head',Y,'y',0,-60,.25),('head',ROT,'r',0,0,.004),('head',SX,'sx',1,0,.004),('head',SY,'sy',1,0,.004),('face',X,'fx',0,0,.25),('face',Y,'fy',0,0,.25)):
        t[(N[o_],p)]=traced(lambda f:at(f,k,d)+add,120,tol)
    closed=name=='Chill'
    t[(N['smile'],SX)]=[(0,1 if closed else 0,LIN)]; t[(N['open'],SX)]=[(0,0 if closed else 1,LIN)]; t[(N['open'],SY)]=traced(lambda f:at(f,'m',.7),120,.02)
    t[(N['eyes'],SY)]=blink(20+ix*37%80); swing=[(f,v,e) for f,v,e in traced(lambda f:at(f,'a',.16*S_(PI*f/30)),120,.006)]; wob(t,swing); anim('Dancing',LX['dance'],120,'loop',t)
    t=B(); t[(N['head'],SY)]=[(0,.9,EIO),(90,.96,EIO),(180,.9,LIN)]; t[(N['head'],SX)]=[(0,1.05,EIO),(90,1.02,EIO),(180,1.05,LIN)]; t[(N['head'],ROT)]=[(0,.12,EIO),(90,.09,EIO),(180,.12,LIN)]
    t[(N['eyes'],SY)]=[(0,.12,LIN)]; t[(N['smile'],SX)]=[(0,0,LIN)]; t[(N['open'],SX)]=[(0,.4,EIO),(90,.55,EIO),(180,.4,LIN)]; t[(N['open'],SY)]=[(0,.35,EIO),(90,.7,EIO),(180,.35,LIN)]; t[(N['face'],Y)]=[(0,5,LIN)]
    wob(t,[(0,.12,EIO),(90,.08,EIO),(180,.12,LIN)]); anim('Asleep',LX['sleep'],180,'loop',t)
    r_=lambda y=196,sx=1,sy=1,ro=0:{(N['root'],X):[(0,120,LIN)],(N['root'],Y):[(0,y,LIN)],(N['root'],SX):[(0,sx,LIN)],(N['root'],SY):[(0,sy,LIN)],(N['root'],ROT):[(0,ro,LIN)]}
    anim('Rest',LX['hrest'],1,'oneShot',r_())
    if name in JUMPS:
        J=JUMPS[name]; get=lambda f,k,d:J(f/60).get(k,d)
        anim('Hype',LX['hype'],60,'oneShot',{(N['root'],p):traced(lambda f:get(f,k,d)+add,60,tol) for p,k,d,add,tol in((X,'x',0,120,.25),(Y,'y',0,196,.25),(SX,'sx',1,0,.004),(SY,'sy',1,0,.004),(ROT,'r',0,0,.004))})
    else: anim('Hype',LX['hype'],56,'oneShot',{(N['root'],X):[(0,120,LIN)],(N['root'],Y):[(0,196,'hold'),(9,196,OUT),(25,172,IN),(40,196,LIN)],
      (N['root'],SX):[(0,1,EIO),(9,1.18,OUT),(16,.88,EIO),(26,1,IN),(40,1.14,OUT),(48,.97,EIO),(56,1,LIN)],(N['root'],SY):[(0,1,EIO),(9,.76,OUT),(16,1.15,EIO),(26,1,IN),(40,.82,OUT),(48,1.05,EIO),(56,1,LIN)],
      (N['root'],ROT):[(0,0,EIO),(9,-.1,OUT),(24,.16,IN),(40,0,LIN)]})
    w(f'</Artboard><ComponentAsset artboardId="{ab}" name="{name}"/>')
    w(f'<ViewModel defaultInstanceId="{vi}" name="{name}" id="{vm}"><ViewModelPropertyNumber name="mood" id="{md}"/><ViewModelPropertyTrigger name="hype" id="{hy}"/><ViewModelInstance exports="true" name="Default" id="{vi}"><ViewModelInstanceNumber propertyValue="0" viewModelPropertyId="{md}"/><ViewModelInstanceTrigger propertyValue="0" viewModelPropertyId="{hy}"/></ViewModelInstance></ViewModel>')
for i_,(n_,e,c_) in enumerate(CAST): avatar(i_,n_,e,c_)

# ───────────── Stickers: what people throw at each other. Sent as the emoji, so older apps still show something.
# Parts go front to back: name, (x, y) it turns around, shapes, and how it moves over u (0 to 1), one loop.
YEL,ORG,SKY,WHT='FFFFC93C','FFFF6A2B','FF3BA0FF','FFFFFFFF'
two=lambda u:frac(u*2)
def thump(u,at): d=u-at; return math.exp(-d*16)*(1-math.exp(-d*70)) if d>0 else 0
heart='M 0 34 C -14 22 -40 6 -40 -14 C -40 -34 -14 -40 0 -20 C 14 -40 40 -34 40 -14 C 40 6 14 22 0 34 Z'
line=lambda x1,y1,x2,y2,c,w_,**k:G(poly([(x1,y1),(x2,y2)],0,False),None,c,w_,**k)
bit=lambda i,c,dx,dy:(f'Bit {i}',(-12,8),[G(rc(9,9,2.5) if i%2 else el(9,9),c,stick=True)],lambda u,i=i,dx=dx,dy=dy:(lambda v:dict(x=-12+dx*(1-(1-v)**2),y=8+dy*(1-(1-v)**2)+30*v*v,r=7*v,o=min(1,(1-v)*2.5),sx=min(1,v*9),sy=min(1,v*9)))(frac(u+.02*i)))
STICKERS=[
('Fire','🔥',60,[('Core',(0,38),[G(bez('M 0 -40 C 14 -26 22 -18 21 -6 C 20 6 12 10 0 10 C -12 10 -20 6 -21 -6 C -22 -18 -10 -26 0 -40 Z'),YEL)],lambda u:dict(sy=1+.2*S_(4*PI*u+1),sx=1-.08*S_(4*PI*u+1),r=.08*S_(2*PI*u))),
  ('Flame',(0,40),[G(bez('M 4 -88 C 10 -66 32 -56 40 -32 C 50 -6 34 12 0 12 C -34 12 -50 -8 -40 -30 C -36 -40 -30 -46 -28 -56 C -20 -52 -16 -48 -14 -42 C -6 -54 0 -70 4 -88 Z'),ORG,stick=True)],lambda u:dict(sy=1+.09*S_(4*PI*u),sx=1-.06*S_(4*PI*u),r=.05*S_(2*PI*u+1)))]),
('Heart','❤️',60,[('Heart',(0,4),[G(bez('M -26 -16 C -25 -23 -20 -26 -14 -26'),None,'FFFF9DB0',6),G(bez(heart),'FFF2304F',stick=True)],lambda u:dict(sx=1+.5*thump(u,.02)+.36*thump(u,.24),sy=1+.5*thump(u,.02)+.36*thump(u,.24),r=.06*S_(2*PI*u)))]),
('Sob','😭',60,[(f'Drop {i}{"L" if s_<0 else "R"}',(17*s_,8),[G(bez('M 0 -9 C 5 -2 7 2 7 5 C 7 9 4 11 0 11 C -4 11 -7 9 -7 5 C -7 2 -5 -2 0 -9 Z'),SKY,stick=True)],lambda u,i=i,s_=s_:(lambda v:dict(x=(17+20*v)*s_,y=-2+50*v*v,o=min(1,v*8,(1-v)*5),r=-.5*s_*v))(frac(u*1+i/3))) for i in range(3) for s_ in(-1,1)]+[
  ('Face',(0,0),[G(bez(f'M {17*s_-9} -10 C {17*s_-5} -3 {17*s_+5} -3 {17*s_+9} -10'),None,I_,5) for s_ in(-1,1)]+[line(27*s_,-26,13*s_,-22,I_,4) for s_ in(-1,1)]+[G(el(30,24),I_,y=21,name='Mouth'),G(el(88,86),YEL,stick=True)],lambda u:dict(x=1.6*S_(12*PI*u),y=1.5*S_(4*PI*u),r=.07*S_(4*PI*u)))]),
('Skull','💀',60,[('Top',(0,-10),[G(el(20,24),I_,x=17*s_,y=2) for s_ in(-1,1)]+[G(poly([(0,14),(-5,23),(5,23)],2),I_),G(bez('M 0 -38 C 30 -38 44 -20 44 2 C 44 18 34 28 22 30 L -22 30 C -34 28 -44 18 -44 2 C -44 -20 -30 -38 0 -38 Z'),PALE,stick=True)],lambda u:dict(y=-10-6*arc(two(u)),r=-.12*S_(2*PI*u))),
  ('Jaw',(0,28),[line(x,-4,x,8,I_,4) for x in(-9,0,9)]+[G(rc(42,24,8),PALE,y=2,stick=True)],lambda u:dict(y=28+7*arc(two(u)),r=-.06*S_(2*PI*u)))]),
('Dance','🕺',60,[('Head',(0,-34),[G(bez('M -13 -2 C -15 -20 15 -20 13 -2 C 6 -9 -6 -9 -13 -2 Z'),I_),G(el(24,25),YEL,stick=True)],lambda u:dict(x=5*S_(2*PI*u),r=.2*S_(2*PI*u))),
  ('Arm up',(11,-15),[G(el(11,11),YEL,x=24,y=-24,stick=True),line(0,0,22,-22,'FF7C55E0',10,stick=True)],lambda u:dict(r=.9*(ease(u*5)-ease((u-.5)*5)),x=11+3*S_(2*PI*u))),
  ('Arm down',(-11,-15),[G(el(11,11),YEL,x=-20,y=20,stick=True),line(0,0,-19,18,'FF7C55E0',10,stick=True)],lambda u:dict(r=1.1*(ease(u*5)-ease((u-.5)*5)),x=-11+3*S_(2*PI*u))),
  ('Body',(0,-4),[G(poly([(-6,-16),(0,-4),(6,-16)],0),PALE),G(rc(30,34,10),'FFA982FF',stick=True)],lambda u:dict(x=-3*S_(2*PI*u),r=-.12*S_(2*PI*u))),
  ('Leg L',(-7,12),[line(-5,32,-14,32,I_,8,stick=True),line(0,0,-5,30,'FF7C55E0',11,stick=True)],lambda u:dict(r=.34*arc(frac(u*2))*(u<.5),x=-7-4*S_(2*PI*u))),
  ('Leg R',(7,12),[line(5,32,14,32,I_,8,stick=True),line(0,0,5,30,'FF7C55E0',11,stick=True)],lambda u:dict(r=-.34*arc(frac(u*2))*(u>=.5),x=7-4*S_(2*PI*u)))]),
('Shout','🗣️',60,[(f'Wave {i}',(10,0),[G(bez(f'M {10+i*13} {-9-i*7} C {17+i*14} {-4-i*2} {17+i*14} {4+i*2} {10+i*13} {9+i*7}'),None,LIME,7,stick=True)],lambda u,i=i:(lambda v:dict(o=max(0,min(1,v*7,(1-v)*2.2)),x=6+7*v))(frac(two(u)-i*.16))) for i in range(3)]+[
  ('Tongue',(-20,11),[G(el(28,16),PINK)],lambda u:dict(sy=.5+.6*arc(two(u)),y=6+7*arc(two(u)))),
  ('Mouth',(-20,0),[G(rc(26,8,4),WHT,y=-13),G(el(42,36),I_),G(el(62,56),'FFF2304F',stick=True)],lambda u:dict(sy=.62+.44*arc(two(u)),sx=1.08-.12*arc(two(u)),r=-.06))]),
('Hundred','💯',60,[(f'Digit {i}',(x,-6),[g],lambda u,i=i,x=x:dict(y=-6-13*arc(max(0,min(1,(two(u)*1.5-i*.2))))),) for i,x,g in((0,-34,G(poly([(-9,-14),(2,-22),(2,20)],0,False),None,'FFF2304F',10,stick=True)),(1,-6,G(el(24,40),None,'FFF2304F',10,stick=True)),(2,29,G(el(24,40),None,'FFF2304F',10,stick=True)))]+[
  (f'Line {i}',(-40+i*8,28+i*12),[line(0,0,72-i*18,-6,'FFF2304F',7,stick=True)],lambda u,i=i:dict(sx=.25+.75*ease((u-.08-i*.12)/.25)*(1-ease((u-.9)/.1)))) for i in(0,1)]),
('Party','🎉',90,[bit(i,c,dx,dy) for i,(c,dx,dy) in enumerate(((PINK,46,-52),(SKY,20,-62),(LIME,58,-22),(YEL,-6,-56),('FFA982FF',62,-46),(PINK,36,-34)))]+[
  ('Cone',(-22,20),[line(-12,-7,5,13,PINK,6),line(-18,6,-6,19,SKY,6),G(bez('M 8 -26 C 18 -22 26 -14 28 -4 C 20 -2 4 -14 8 -26 Z'),I_),G(poly([(8,-28),(30,-4),(-24,24)],6),'FFFFB627',stick=True)],lambda u:(lambda k:dict(x=-22-8*k,y=20+8*k,sx=1+.12*k,sy=1-.06*k))(thump(u,0)*1.4))]),
('Eyes','👀',120,[(f'Pupil {s_}',(23*s_,0),[G(el(7,8),WHT,x=4,y=-7),G(el(20,26),I_)],lambda u,s_=s_:dict(x=23*s_+snap(u*4,[-8,-8,8,8],.16),y=snap(u*4,[2,2,-3,2],.16),sy=1-.9*max(0,1-abs(u-.46)/.04))) for s_ in(-1,1)]+[
  (f'Eye {s_}',(23*s_,0),[G(el(42,58),WHT,stick=True)],lambda u:dict(sy=1-.88*max(0,1-abs(u-.46)/.04))) for s_ in(-1,1)]),
('Rocket','🚀',60,[('Ship',(0,-6),[G(el(17,17),SKY,y=-12),G(el(25,25),I_,y=-12),G(bez('M 0 -46 C 10 -38 16 -30 18 -22 L -18 -22 C -16 -30 -10 -38 0 -46 Z'),PINK),G(bez('M 0 -46 C 22 -30 26 4 14 24 L -14 24 C -26 4 -22 -30 0 -46 Z'),PALE,stick=True)]+[G(bez(f'M {17*s_} -2 C {34*s_} 8 {36*s_} 22 {32*s_} 32 L {12*s_} 20 Z'),PINK,stick=True) for s_ in(-1,1)],lambda u:dict(x=1.4*S_(14*PI*u),y=-6-5*S_(2*PI*u),r=.05*S_(4*PI*u))),
  ('Blast in',(0,20),[G(bez('M -7 -4 C -8 8 -3 14 0 20 C 3 14 8 8 7 -4 Z'),YEL)],lambda u:dict(sy=1+.4*S_(10*PI*u),y=20-5*S_(2*PI*u))),
  ('Blast',(0,20),[G(bez('M -13 -4 C -15 14 -6 22 0 34 C 6 22 15 14 13 -4 Z'),ORG,stick=True)],lambda u:dict(sy=1+.26*S_(8*PI*u),y=20-5*S_(2*PI*u)))]),
('Clap','👏',30,[('Pop',(0,-32),[line(x1,y1,x2,y2,LIME,6,stick=True) for x1,y1,x2,y2 in((0,-8,0,-20),(-14,-4,-23,-13),(14,-4,23,-13))],lambda u:dict(o=max(0,1-u*2.6),sx=.7+.6*u,sy=.7+.6*u))]+[
  (f'Hand {s_}',(10*s_,38),[line(x*s_,-30,(x-1)*s_,l_,c,10,stick=True) for x,l_ in((-4,-56),(6,-58),(16,-52))]+[line(23*s_,-14,31*s_,-30,c,10,stick=True),G(rc(34,38,14),c,x=6*s_,y=-18,stick=True)],lambda u,s_=s_:dict(r=.42*s_*arc(u)**.8,x=(9+7*arc(u))*s_)) for s_,c in((1,YEL),(-1,'FFFFB03A'))]),
('Crown','👑',120,[('Glint',(24,-26),[G(poly([(0,-13),(3,-3),(13,0),(3,3),(0,13),(-3,3),(-13,0),(-3,-3)]),WHT)],lambda u:(lambda k:dict(sx=k,sy=k,r=1.6*u))(max(0,S_(4*PI*u)))),
  ('Crown',(0,30),[G(el(11,11),c,x=x,y=-7) for x,c in((-22,PINK),(0,SKY),(22,LIME))]+[G(el(12,12),PINK,x=x,y=y,stick=True) for x,y in((-42,-48),(0,-64),(42,-48))]+[G(bez('M -36 4 L -42 -44 L -20 -24 L 0 -58 L 20 -24 L 42 -44 L 36 4 Z'),'FFFFB627',stick=True)],lambda u:dict(r=.13*S_(2*PI*u),y=30-9*arc(two(u)),sy=1-.1*land(two(u)),sx=1+.06*land(two(u))))]),
]
def sticker(ix,name,frames,parts):
    ab,sty,al=nid(),nid(),nid(); T_={}; fit={'Party':(1.08,-7,9),'Shout':(.88,-9,0),'Fire':(.94,0,5),'Rocket':(.94,0,1),'Clap':(.84,0,3)}.get(name,(1,0,0))
    w(f'<!-- {name} --><Artboard x="{560+(ix%8)*150}" y="{1800+ix//8*150}" clip="false" styleId="{sty}" width="120" height="120" name="{name}" id="{ab}"><LayoutComponentStyle name="Style" id="{sty}"/><Node x="{60+fit[1]}" y="{60+fit[2]}" scaleX="{fit[0]}" scaleY="{fit[0]}" name="All" id="{al}">')
    for outline in(False,True):
        for nm,(px,py),shapes,fn in parts:
            sh=[g for g in shapes if g.stick] if outline else shapes
            if not sh: continue
            i=nid(); w(f'<Node x="{px}" y="{py}" name="{nm}{" outline" if outline else ""}" id="{i}">'+''.join(g.xml(outline) for g in sh)+'</Node>')
            seen=[fn(f/frames) for f in range(0,frames,2)]
            for k,p_,d,tol in(('x',X,px,.2),('y',Y,py,.2),('r',ROT,0,.006),('sx',SX,1,.006),('sy',SY,1,.006),('o',OP,1,.02)):
                if any(k in q for q in seen):
                    pts=[(f,round(fn(min(f,frames-.01)/frames).get(k,d),4)) for f in range(0,frames+1,2)]; T_[(i,p_)]=[(f,v,LIN) for f,v in slim(pts,tol)]
    w('</Node>'); anim('Loop',nid(),frames,'loop',T_); w('</Artboard>')
for i_,(n_,e,fr,ps) in enumerate(STICKERS): sticker(i_,n_,fr,ps)

w('</Rive>')
import xml.dom.minidom as m
s='\n'.join(out); open(HERE+'/scene.rml','w').write(m.parseString(s.replace('\n','')).toprettyxml(indent='  ').split('\n',1)[1])

# ───────────── The same scene as plain drawing data
F=lambda v:float(f'{v:.3f}'); num=lambda e,k,d=0:float(e.get(k,d)); fs=lambda *v:' '.join(f'{x:.2f}'.rstrip('0').rstrip('.') for x in v)
def ellipse_d(w_,h):
    a,b=w_/2,h/2; k=.5522847
    return f'M {fs(a,0)} C {fs(a,b*k,a*k,b,0,b)} C {fs(-a*k,b,-a,b*k,-a,0)} C {fs(-a,-b*k,-a*k,-b,0,-b)} C {fs(a*k,-b,a,-b*k,a,0)} Z'
def corners_d(pts,closed):  # straight vertices with optional rounding
    n_=len(pts); r='' 
    for i in range(n_):
        x,y,q=pts[i]
        if q and closed:
            px,py,_=pts[i-1]; nx,ny,_=pts[(i+1)%n_]; la,lb=math.dist((x,y),(px,py)),math.dist((x,y),(nx,ny))
            ang=math.acos(max(-1,min(1,((px-x)*(nx-x)+(py-y)*(ny-y))/la/lb))); cut=min(q/math.tan(ang/2),la/2,lb/2); rad=cut*math.tan(ang/2); h=4/3*math.tan((math.pi-ang)/4)*rad
            a=(x+(px-x)*cut/la,y+(py-y)*cut/la); b=(x+(nx-x)*cut/lb,y+(ny-y)*cut/lb)
            r+=f'{"L" if r else "M"} {fs(*a)} C {fs(a[0]+(x-a[0])*h/cut,a[1]+(y-a[1])*h/cut,b[0]+(x-b[0])*h/cut,b[1]+(y-b[1])*h/cut,*b)} '
        else: r+=f'{"L" if r else "M"} {fs(x,y)} '
    return (r+('Z' if closed else '')).strip()
def path_d(e):
    if e.tag=='Ellipse': return ellipse_d(num(e,'width'),num(e,'height'))
    if e.tag=='Rectangle':
        a,b,q=num(e,'width')/2,num(e,'height')/2,num(e,'cornerRadiusTL'); return corners_d([(-a,-b,q),(a,-b,q),(a,b,q),(-a,b,q)],True)
    closed=e.get('isClosed')=='true'; V=list(e)
    if V[0].tag=='StraightVertex': return corners_d([(num(v_,'x'),num(v_,'y'),num(v_,'radius')) for v_ in V],closed)
    pt=lambda v_,k:(num(v_,'x')+num(v_,k+'Distance')*math.cos(num(v_,k+'Rotation')),num(v_,'y')+num(v_,k+'Distance')*math.sin(num(v_,k+'Rotation')))
    r=f'M {fs(num(V[0],"x"),num(V[0],"y"))}'
    for a,b in zip(V,V[1:]+(V[:1] if closed else [])): r+=f' C {fs(*pt(a,"out"),*pt(b,"in"),num(b,"x"),num(b,"y"))}'
    return r+(' Z' if closed else '')
def artboard(ab):
    index={}; PROP={13:'x',14:'y',15:'r',16:'sx',17:'sy',18:'o',114:'t0',115:'t1'}
    def node(e):
        o={}; me=[0]
        for k,a,d in(('x','x',0),('y','y',0),('r','rotation',0),('sx','scaleX',1),('sy','scaleY',1),('o','opacity',1)):
            if num(e,a,d)!=d: o[k]=F(num(e,a,d))
        if e.get('id'): index[e.get('id')]=o
        if e.tag=='Shape':
            ps=[q for q in e if q.tag in('Ellipse','Rectangle','PointsPath')]; st_=e.find('Stroke'); fi=e.find('Fill')
            if st_ is not None: o['s']='#'+st_.find('SolidColor').get('colorValue')[2:]; o['w']=num(st_,'thickness'); o['cap']=st_.get('cap')
            if fi is not None: o['f']='#'+fi.find('SolidColor').get('colorValue')[2:]
            tr=st_.find('TrimPath') if st_ is not None else None
            if tr is not None: index[tr.get('id')]=o; o['rays']=[[F(num(v_,a)) for v_ in q for a in('x','y')] for q in ps]
            else: o['d']=' '.join(path_d(q) for q in ps)
        kids=[node(q) for q in e if q.tag in('Node','Shape')]
        if kids: o['c']=kids[::-1]  # painted back to front
        return o
    root=node(ab); anims={}; used={}
    for an_ in ab.iter('LinearAnimation'):
        tr=[]
        for ob in an_:
            o=index[ob.get('objectId')]
            i=used.setdefault(ob.get('objectId'),len(used)); o['id']=i
            for kp in ob:
                ks=[]
                for k_ in kp:
                    ci=k_.find('CubicEaseInterpolator'); row=[int(k_.get('frame')),F(num(k_,'value'))]
                    if k_.get('interpolationType')=='hold': row.append(0)
                    elif ci is not None: row+= [float(ci.get(q)) for q in('x1','y1','x2','y2')]
                    ks.append(row)
                tr.append([i,PROP[int(kp.get('propertyKey'))],ks])
        anims[an_.get('name')]={'frames':int(an_.get('duration')),'loop':an_.get('loopValue')=='loop','tracks':tr}
    return {'w':int(ab.get('width')),'h':int(ab.get('height')),'root':root.get('c',[]),'anims':anims}
doc=ET.fromstring(s); data={a.get('name'):artboard(a) for a in doc.iter('Artboard') if a.get('name')!='Loop'}
data={'emoji':{n_:e_ for n_,e_,_ in CAST},'earned':EARNED,'stickers':{e_:n_ for n_,e_,*_ in STICKERS},'art':data}
import sys  # pass the web site's copy as an argument to update it too
for p_ in (HERE+'/../assets/characters.json',*sys.argv[1:]): json.dump(data,open(p_,'w'),ensure_ascii=False,separators=(',',':'))
