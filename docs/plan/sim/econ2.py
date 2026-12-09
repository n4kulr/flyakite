import econ, statistics
def scost(lv):
    early={1:50,2:250,3:450,4:800,5:1300,6:2200}
    return early.get(lv, round(550*1.72**(lv-2)))
econ.scost=scost
R=[econ.run() for _ in range(300)]
for L,name in [(3,'Breeze'),(7,'Cloud Sea'),(15,'Storm Front'),(25,'Aurora')]:
    v=sorted(r[L] for r in R if L in r)
    print(f"{name:12s} median {statistics.median(v):6.1f} min  (p25 {v[len(v)//4]:.1f}, p75 {v[3*len(v)//4]:.1f})")
