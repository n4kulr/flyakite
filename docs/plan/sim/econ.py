import random, statistics
LAYERS=[(1,[1,3,10]),(3,[4,12,38]),(7,[14,40,125]),(15,[160,450,1400]),(25,[1500,4200,13000])]
W=[.65,.28,.07]
MUT=[(1,.8967),(2,.08),(3,.02),(8,.003),(20,.0003)]
def scost(lv): return 50 if lv==1 else round(550*1.72**(lv-2))
def roll(lv):
    L=[l for l in LAYERS if lv>=l[0]][-1][1]
    b=random.choices(L,W)[0]
    s=min(3,max(.5,random.lognormvariate(0,.25)))
    m=random.choices([x for x,_ in MUT],[p for _,p in MUT])[0]
    return b*s*m
def run(cast=50, cutloss=.15, side=.35):
    t=0;cash=0;lv=1;pen=[];slots=6;carry=4;reel=1.0;sidecash=0
    cl=200;rl=150;pl=300
    marks={}
    first=True
    while t<4*3600 and lv<25:
        n=3 if first else carry
        catches=[roll(lv) for _ in range(n)]
        if first: catches[-1]*=2; first=False
        dur=cast if t>30 else 25
        t+=dur+ 6/reel
        cash+=sum(pen)*(dur+6/reel)
        if lv>=7 and random.random()<cutloss: catches=[]
        for c in catches:
            cash+=5*c
            if len(pen)<slots: pen.append(c)
            else:
                pen.sort()
                if c>pen[0]: cash+=10*pen[0]; pen[0]=c
                else: cash+=10*c
        # spend
        while True:
            bought=False
            if cash>=scost(lv) and (sidecash>=side*(cash) or min(cl,rl,pl)>cash):
                cash-=scost(lv); lv+=1; bought=True
                for L in (3,7,15,25):
                    if lv==L and L not in marks: marks[L]=t/60
            opts=[('c',cl),('r',rl),('p',pl)]
            k,cst=min(opts,key=lambda x:x[1])
            if cash>=cst and not bought:
                cash-=cst; bought=True
                if k=='c' and carry<12: carry+=1; cl*=2.4
                elif k=='r': reel*=1.15; rl*=2.1
                elif k=='p' and slots<20: slots+=1; pl*=2.0
                else:
                    if k=='c': cl=9e18
                    if k=='p': pl=9e18
            if not bought: break
    return marks
R=[run() for _ in range(200)]
for L,name in [(3,'Breeze'),(7,'Cloud Sea'),(15,'Storm Front'),(25,'Aurora')]:
    v=[r[L] for r in R if L in r]
    print(f"{name:12s} reached {len(v)}/200  median {statistics.median(v):6.1f} min" if v else f"{name}: never")
