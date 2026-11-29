import os
PLANS=os.environ.get('MVB_PLANS', os.path.join(os.path.dirname(__file__), '..', 'plans'))  # floor-plan images (not committed)
import sys, runpy, cv2, numpy as np
sys.argv=['mvb2.py','mvb2.json']
d=runpy.run_path('mvb2.py')
Z=cv2.imread(os.path.join(PLANS,'MVB_ground_floor_zoomed.jpg'))
G=cv2.imread(os.path.join(PLANS,'MVB_ground_floor.jpg'))
S=2
zi=cv2.resize(Z,None,fx=S,fy=S)
def P(pts): return np.array([[int(x*S),int(y*S)] for x,y in pts],np.int32).reshape(-1,1,2)
cv2.polylines(zi,[P(d['FOOT'])],True,(0,0,255),2)
cols=[(255,0,0),(0,160,0),(200,0,200),(0,140,255),(120,60,0)]
for k,(name,kind,fst,poly) in enumerate(d['ROOMS']):
    c=cols[k%len(cols)]
    cv2.polylines(zi,[P(poly)],True,c,2)
    cx=int(np.mean([p[0] for p in poly])*S); cy=int(np.mean([p[1] for p in poly])*S)
    cv2.putText(zi,name[:14],(cx-40,cy),cv2.FONT_HERSHEY_SIMPLEX,0.5,c,2)
for (p,w,lab) in d['DOORS']:
    cv2.circle(zi,(int(p[0]*S),int(p[1]*S)),6,(0,200,255),-1)
for a,b in d['SECTION_EDGES']:
    cv2.line(zi,(int(a[0]*S),int(a[1]*S)),(int(b[0]*S),int(b[1]*S)),(255,200,0),3)
cv2.imwrite('ov_section1.png',zi[int(180*S):int(752*S),int(600*S):int(1179*S)])
# footprint on GF
gi=cv2.resize(G,None,fx=1.5,fy=1.5)
fp=[(x*0.556+502,y*0.556+62) for x,y in d['FOOT']]
cv2.polylines(gi,[np.array([[int(x*1.5),int(y*1.5)] for x,y in fp],np.int32).reshape(-1,1,2)],True,(0,0,255),2)
cv2.imwrite('ov_foot.png',gi)
