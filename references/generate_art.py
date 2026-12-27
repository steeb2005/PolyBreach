from PIL import Image, ImageDraw, ImageFont
import random
OUT='/mnt/user-data/outputs/'
def C(h): return tuple(int(h[i:i+2],16) for i in (0,2,4))+(255,)
INK=C('241c22')
W,H,D=72,36,20   # tile top width/height, side depth

def diamond(x,y):  # inside top face, local coords
    return abs(x+.5-W/2)/(W/2)+abs(y+.5-H/2)/(H/2)<=1

def block(cols,side,seed,depth=D,speck=.22):
    r=random.Random(seed); im=Image.new('RGBA',(W,H+depth)); p=im.load()
    for x in range(W):
        edge=H//2+int((W/2-abs(x+.5-W/2))*H/W)   # bottom of top face
        for y in range(edge-1,min(edge+depth,H+depth)):
            d=y-edge
            base=side[0] if x<W//2 else side[1]
            if (d%9==8) or ((x+(d//9)*7)%15==0): base=side[2]
            elif r.random()<.12: base=side[1] if x<W//2 else side[2]
            if d<3+(x*7%5==0)*2: base=cols[2]        # turf lip
            if d>=depth-1: base='241c22'
            p[x,y]=C(base)
    for y in range(H):
        for x in range(W):
            if diamond(x,y):
                k=r.random()
                p[x,y]=C(cols[1] if k<speck/2 else cols[2] if k<speck else cols[0])
    return im

GRASS=['6f9446','8cab55','567a3b']; DIRT=['8d7455','6e5943','4e3f35']
SAND=['d9bd7e','e8d29a','bd9c63']; SANDS=['b08f62','8f724f','6b533d']
ROCK=['8b877c','a5a092','6c6960']; ROCKS=['7d7468','625a52','443f3d']
SEA=['356f95','4a8cac','2a5a80']; SEAS=['2b587c','214666','193450']

def tree(d,x,y,r):
    pal=r.choice([('2f5433','47713b','7c9c4a'),('27493a','3b6447','668a52'),('4a5f2c','6c8234','a0ac50')])
    h=r.randint(13,17)
    d.ellipse([x-4,y-1,x+4,y+1],fill=(30,45,25,110))
    d.rectangle([x-1,y-5,x+1,y],fill=C('5a3f2e'),outline=INK)
    for i in range(3):              # stacked pine tiers
        top=y-h+i*4; w=3+i; bot=top+7
        d.polygon([(x,top),(x+w,bot),(x-w,bot)],fill=C(pal[1]),outline=INK)
        d.line([(x,top+2),(x-w+2,bot-1)],fill=C(pal[2]))
        d.line([(x+1,top+3),(x+w-2,bot-1)],fill=C(pal[0]))

PAD=40
def tile(kind,seed=0):
    r=random.Random(seed+99); im=Image.new('RGBA',(W,PAD+H+D))
    cols,side={'forest':(GRASS,DIRT),'field':(GRASS,DIRT),'mountain':(ROCK,ROCKS),
      'desert':(SAND,SANDS),'beach':(SAND,SANDS),'ocean':(SEA,SEAS)}[kind]
    b=block(cols,side,seed,speck=.08 if kind=='ocean' else .25); p=b.load()
    if kind=='beach':
        for y in range(H):
            for x in range(W):
                s=(.72-(x/W+y/H-.5))*W+(2 if (x//5)%2 else 0)
                if diamond(x,y) and s<0: p[x,y]=C('f1ead0' if s>-5 else r.choice(['4a8cac','4a8cac','6aa9bd']))
    im.alpha_composite(b,(0,PAD)); d=ImageDraw.Draw(im)
    def spots(n,gap,m=.82):
        out=[]
        for _ in range(3000):
            x,y=r.randint(0,W-1),r.randint(0,H-1)
            if abs(x-W/2)/(W/2)+abs(y-H/2)/(H/2)<m and all((x-a)**2+(2*(y-c))**2>gap*gap for a,c in out):
                out.append((x,y))
                if len(out)==n: break
        return sorted([(x,y+PAD) for x,y in out],key=lambda q:q[1])
    if kind=='forest':
        for x,y in spots(18,9,.9): tree(d,x,y,r)
    if kind=='field':
        for x,y in spots(60,4):
            d.line([(x,y),(x-1,y-3)],fill=C('a9bf62')); d.line([(x+1,y),(x+2,y-2)],fill=C('4d6e34'))
        for x,y in spots(9,11): d.point([(x,y-2),(x+1,y-3),(x+2,y-2)],fill=C(r.choice(['f4e7a1','e99bb0','dfe8f5'])))
    if kind=='mountain':
        def peak(cx,base,w,h):
            top=(cx,base-h); mid=(cx+3,base+5)
            d.polygon([top,(cx-w,base),mid],fill=C('99917f'),outline=INK)
            d.polygon([top,mid,(cx+w,base)],fill=C('645e59'),outline=INK)
            d.polygon([top,(cx-w*.35,base-h*.62),(cx-3,base-h*.68),(cx+1,base-h*.55),(cx+w*.35,base-h*.63)],fill=C('e8e6dc'),outline=INK)
            for i in range(14):
                t=r.random(); xx=cx+int(r.uniform(-.8,.8)*w*t); yy=base-h+int(h*(.45+.55*t))
                d.line([(xx,yy),(xx+2,yy+1)],fill=C('4f4a49'))
        peak(47,PAD+17,17,30); peak(27,PAD+23,20,38)
        for x,y in spots(5,14): 
            if y>PAD+23: d.ellipse([x-3,y-2,x+3,y+2],fill=C('8b877c'),outline=INK)
    if kind=='desert':
        for x,y in spots(12,13): d.arc([x-6,y-2,x+6,y+4],200,340,fill=C('b4925c'))
        for x,y in spots(3,19,.65):
            for box in ([x-2,y-17,x+2,y],[x-8,y-12,x-5,y-7],[x+5,y-15,x+8,y-9]): d.rectangle(box,fill=C('5f8a4e'),outline=INK)
            d.rectangle([x-5,y-9,x-2,y-7],fill=C('5f8a4e')); d.rectangle([x+2,y-11,x+5,y-9],fill=C('5f8a4e'))
    if kind=='beach':
        for x,y in spots(14,8):
            if x/W+(y-PAD)/H-.5<.6: d.point([(x,y),(x+1,y)],fill=C('a98a5a'))
        x,y=26,PAD+20
        for i in range(20): d.rectangle([x-i//6,y-i,x-i//6+2,y-i],fill=C('8a6a45' if i%4 else '5a3f2e'))
        for dx,dy in [(-14,4),(13,5),(-10,-7),(10,-7),(1,-11)]:
            d.polygon([(x-3,y-20),(x-3+dx//2,y-22+dy//2-2),(x-3+dx,y-20+dy),(x-3+dx//2,y-18+dy//2)],fill=C('4f8a45'),outline=INK)
    if kind=='ocean':
        for x,y in spots(14,11):
            d.line([(x-4,y),(x-1,y-1),(x+2,y)],fill=C('8cc3cf')); d.point((x+3,y+1),fill=C('cfe8e6'))
    return im

# ---------- characters: hand-placed pixel maps ----------
FRONT=[
"........kkkkk.........",
"......kkhhhhhkk.......",
".....khhHHhhhhhk......",
"....khHHhhhhhhhhk.....",
"....khHhhhhhhhhhdk....",
"...khhhhhhhhhhhhdk....",
"...khhhkhhhkhhhhdk....",
"...khhksshksshhddk....",
"...khksssssssshddk....",
"....kssessssessdk.....",
"....kssessssessdk.....",
".....kssssssssSk......",
"......kSsssssSk.......",
".....kkkkSSkkkk.......",
"....kaAcccccccaak.....",
"...kaAAkccccckaaak....",
"...kaakcCccccCkaak....",
"...kCCkcCccccCkCCk....",
"...ksskbbbbbbbkssk....",
"...ksskcCcccCCkssk....",
"....kkkcCcCcCCkkk.....",
"......kppkkkppk.......",
"......kppk.kppk.......",
"......kppk.kppk.......",
".....kooOk.kooOk......",
".....kooOk.kooOk......",
"....kkkkkk.kkkkkk.....",
]
BACK=FRONT[:6]+[
"...khhhhhhhhhhhhdk....",
"...khhhhhhhhhhhddk....",
"...khhhhhhhhhhdddk....",
"....khhhhhhhhhddk.....",
"....khhhdhhhdhddk.....",
".....kddhhdhhddk......",
"......kkdddddkk......."]+FRONT[13:]
for i in (14,15,16,17): BACK[i]=BACK[i].replace('A','c')

BASEPAL=dict(k='241c22',s='efc29a',S='c98d6c',e='3a2830',h='a8a29a',H='d2ccc0',d='77716e',
 c='9a9a9a',C='70707a',a='b8b8b8',A='d8d8d8',b='55505a',p='6a6660',o='5b514a',O='3f3834',
 m='cfd6dd',n='8a94a6',g='d9a840',w='7a5235',r='b5403a')
def pal(**kw): return {**BASEPAL,**kw}

def sprite(kind='base',back=False):
    P={'base':pal(),
     'knight':pal(h='d8a848',H='f4d578',d='9c6b32',c='3f5f96',C='2c4068',a='9aa6b8',A='dde4ee',p='4a4a62'),
     'archer':pal(h='9a4f32',H='c8764a',d='663024',c='5d7d45',C='3f5832',a='9c7a50',A='c2a070',p='6b5640'),
     'mage':pal(h='e4e0ee',H='ffffff',d='a49cbc',c='7a3f74',C='542c55',a='8d4f86',A='b070a4',p='3f2c48'),
     'rogue':pal(h='3d3a52',H='62607e',d='27243a',c='a04a3c',C='6f302e',a='5a5058',A='7c7078',p='3a363e')}[kind]
    im=Image.new('RGBA',(34,44)); d=ImageDraw.Draw(im); ox,oy=6,14
    k=INK
    def body():
        for y,row in enumerate(BACK if back else FRONT):
            for x,ch in enumerate(row):
                if ch!='.': im.putpixel((x+ox,y+oy),C(P[ch]))
    def rect(b,c): d.rectangle(b,fill=C(P[c]),outline=k)
    def weapon():
        if kind=='knight':
            d.polygon([(3,10),(5,13),(5,31),(2,31),(2,13)],fill=C(P['m']),outline=k)
            d.line([(4,14),(4,30)],fill=C(P['n'])); rect([0,31,7,33],'g'); rect([2,33,5,37],'w')
        if kind=='archer':
            d.arc([22,13,32,41],270,90,fill=k,width=3); d.arc([22,14,31,40],270,90,fill=C(P['w']))
            d.line([(27,13),(27,41)],fill=C('d8d0c0'))
        if kind=='mage':
            rect([26,11,28,41],'w'); d.ellipse([23,6,31,13],fill=C('6fd0d8'),outline=k); d.point([(25,8),(26,8),(25,9)],fill=C('ffffff'))
        if kind=='rogue':
            for x in (6,25): d.polygon([(x,33),(x+2,33),(x+2,40),(x+1,42),(x,40)],fill=C(P['m']),outline=k)
    if back: weapon()
    if kind=='knight' and not back: cape=None
    body()
    if kind=='knight' and back:
        d.polygon([(12,28),(21,28),(25,39),(9,39)],fill=C(P['r']),outline=k)
    if kind=='mage':
        d.polygon([(11,35),(22,35),(24,39),(9,39)],fill=C(P['c']),outline=k)
        d.polygon([(8,19),(17,3),(22,5),(20,9),(26,19)],fill=C(P['c']),outline=k)
        d.polygon([(4,20),(16,16),(30,20),(17,22)],fill=C(P['a']),outline=k); d.line([(10,18),(23,18)],fill=C(P['g']),width=2)
    if kind=='archer':
        d.polygon([(8,18),(14,11),(22,13),(27,19),(9,19)],fill=C(P['c']),outline=k)
        d.line([(22,14),(29,7)],fill=C('e9e2d0'),width=2)
    if kind=='rogue':
        rect([9,19,24,21],'r'); d.line([(24,21),(28,25)],fill=C(P['r']),width=2)
    if not back: weapon()
    return im

def up(im,n): return im.resize((im.width*n,im.height*n),Image.NEAREST)
BG=C('2b2a38')
def font(s):
    try: return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',s)
    except: return ImageFont.load_default()
def text(d,xy,t,s=20): d.text(xy,t,font=font(s),fill=C('f1e6c8'),anchor='mm')

# 1 terrain sheet
kinds=['forest','field','mountain','desert','beach','ocean']
sh=Image.new('RGBA',(320,260),BG)
for i,n in enumerate(kinds): sh.alpha_composite(tile(n,i),(8+(i%3)*104,8+(i//3)*126))
sh=up(sh,4); d=ImageDraw.Draw(sh)
for i,n in enumerate(kinds): text(d,((8+(i%3)*104+48)*4,(8+(i//3)*126+122)*4),n.upper(),24)
sh.save(OUT+'1_terrain_tiles.png')

# 2 character sheet
ks=['base','knight','archer','mage','rogue']
cs=Image.new('RGBA',(220,108),BG)
for i,n in enumerate(ks):
    cs.alpha_composite(sprite(n),(5+i*43,4)); cs.alpha_composite(sprite(n,True),(5+i*43,54))
cs=up(cs,6); d=ImageDraw.Draw(cs)
for i,n in enumerate(ks):
    text(d,((22+i*43)*6,50*6),n.upper()+' · front'); text(d,((22+i*43)*6,101*6),'back')
cs.save(OUT+'2_characters.png')

# 3 scale mockup map
grid=["mmffggo","mffgggb","ffgggbo","fggggbo","dggfgbo","ddgffbo","dddgbbo"]
names=dict(m='mountain',f='forest',g='field',d='desert',b='beach',o='ocean')
N=7; mp=Image.new('RGBA',(N*W+32,N*H+D+PAD+32),BG)
def pos(c,r): return (16+(c-r)*W//2+(N-1)*W//2, 16+(c+r)*H//2)
units={(2,3):('knight',False),(3,2):('archer',False),(1,4):('mage',False),(4,3):('rogue',True),(2,1):('base',False)}
for s in range(2*N-1):
    for r in range(N):
        c=s-r
        if not 0<=c<N: continue
        x,y=pos(c,r); mp.alpha_composite(tile(names[grid[r][c]],r*7+c),(x,y))
        if (c,r) in units:
            u,b=units[(c,r)]; dr=ImageDraw.Draw(mp,'RGBA')
            cx,cy=x+W//2,y+PAD+H//2+6
            sh_=Image.new('RGBA',mp.size); ImageDraw.Draw(sh_).ellipse([cx-12,cy-4,cx+12,cy+4],fill=(20,20,30,110)); mp.alpha_composite(sh_)
            mp.alpha_composite(sprite(u,b),(cx-17,cy-41))
up(mp,3).save(OUT+'3_scale_mockup.png')
up(sprite('base'),1).save(OUT+'base_character_front_1x.png'); sprite('base',True).save(OUT+'base_character_back_1x.png')
