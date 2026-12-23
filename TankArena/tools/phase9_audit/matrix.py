import json, math, glob, sys, re
sys.path.insert(0,'/home/user/audit')
from analyze import collect, stats, in_sub
R='/home/user/sandbox/tankarena/TankArena/'
ANCH=1.94; EPS=0.001; BIN=0.02
def chassis_list():
    fs=sorted(glob.glob(R+'assets/enemies/chassis/*/Chassis_*.glb'))
    return fs+[R+'assets/enemies/chassis/chassis_03_heavy/rev02/Vanguard_Heavy_Chassis_Revision_02.glb']
def turret_list():
    return sorted(glob.glob(R+'assets/enemies/turrets/turret_*.glb'))+[R+'assets/enemies/turrets/temporary/temporary_enemy_turret.glb']
def principal_axis(vs):
    n=len(vs); mx=sum(v[0] for v in vs)/n; my=sum(v[1] for v in vs)/n; mz=sum(v[2] for v in vs)/n
    C=[[0]*3 for _ in range(3)]
    for v in vs:
        d=(v[0]-mx,v[1]-my,v[2]-mz)
        for i in range(3):
            for j in range(3): C[i][j]+=d[i]*d[j]
    b=[0.2,0.5,0.9]
    for _ in range(200):
        nb=[sum(C[i][j]*b[j] for j in range(3)) for i in range(3)]
        l=math.sqrt(sum(x*x for x in nb)); b=[x/l for x in nb]
    return [round(x,4) for x in b], (round(mx,4),round(my,4),round(mz,4))
out={'chassis':{}, 'turrets':{}}
TV={}
for f in turret_list():
    v,nn,nd,_=collect(f); name=f.split('/')[-1]
    TV[name]=v
    d={}
    weap=[x for x in v if in_sub(x[4],'Main_Weapon') or in_sub(x[4],'Weapon_Elevation_Pivot')]
    if not weap: weap=[x for x in v if in_sub(x[4],'Enemy_Cannon_Pivot')]
    if weap:
        ax,cen=principal_axis(weap)
        d['weapon_principal_axis']=ax; d['weapon_centroid']=cen
        d['weapon_ext_z']=[round(min(x[2] for x in weap),3),round(max(x[2] for x in weap),3)]
        d['weapon_ext_y']=[round(min(x[1] for x in weap),3),round(max(x[1] for x in weap),3)]
    base=[x for x in v if in_sub(x[4],'Mount_Base') or in_sub(x[4],'Turret_Ring_Outer')]
    if base:
        d['base_radius']=round(max(math.hypot(x[0],x[2]) for x in base),4)
        d['base_y']=[round(min(x[1] for x in base),4),round(max(x[1] for x in base),4)]
    d['max_radius']=round(max(math.hypot(x[0],x[2]) for x in v),4)
    d['min_y']=round(min(x[1] for x in v),4); d['max_y']=round(max(x[1] for x in v),4)
    d['nverts']=len(v)
    out['turrets'][name]=d
# temp turret named pivots
v,nn,nd,_=collect(R+'assets/enemies/turrets/temporary/temporary_enemy_turret.glb')
out['temp_nodes']={k:[round(x,4) for x in vv[0]['world']] for k,vv in nn.items() if k in ('Enemy_Cannon_Pivot','Turret_Ring_Outer','Turret')}
# sweep profiles per turret (relative to anchor plane)
prof={}
for name,v in TV.items():
    p={}
    for x in v:
        h=x[1]-ANCH
        k=math.floor(h/BIN); r=math.hypot(x[0],x[2])
        p[k]=max(p.get(k,0),r)
    prof[name]=p
    out['turrets'][name]['sweep_r_max']=round(max(p.values()),4)
# chassis checks
for f in chassis_list():
    v,nn,nd,_=collect(f); name=f.split('/')[-1]
    iface=[x for x in v if in_sub(x[4],'TURRET_MOUNT_INTERFACE') and any(n.get('mesh') is not None for n in [nd[x[3]]])]
    body=[x for x in v if not in_sub(x[4],'TURRET_MOUNT_INTERFACE')]
    d={}
    d['anchor']=[round(c,4) for c in nn['TURRET_MOUNT_ANCHOR'][0]['world']]
    if iface:
        rr=[math.hypot(x[0],x[2]) for x in iface]
        d['ring_r']=[round(min(rr),4),round(max(rr),4)]
        d['ring_y']=[round(min(x[1] for x in iface),4),round(max(x[1] for x in iface),4)]
        d['interface_mesh']=True
    else:
        d['interface_mesh']=False
    d['body_max_y']=round(max(x[1] for x in body),4)
    keepA_above=[x for x in body if math.hypot(x[0],x[2])<1.15 and x[1]>ANCH+EPS]
    keepA_deck=[x for x in body if math.hypot(x[0],x[2])<1.15 and 1.875<x[1]<=ANCH+EPS]
    keepB=[x for x in body if math.hypot(x[0],x[2])<1.6 and x[1]>2.0]
    d['keepA_above_anchor_plane']=len(keepA_above)
    d['keepA_deck_1875_to_anchor']=len(keepA_deck)
    d['keepB_violations']=len(keepB)
    # sweep: chassis body verts strictly above anchor plane inside turret envelope of each turret
    sw={}
    for tn,p in prof.items():
        c=0
        for x in body:
            h=x[1]-ANCH
            if h<=0.005: continue
            k=math.floor(h/BIN); r=math.hypot(x[0],x[2])
            R_t=max(p.get(k,0),p.get(k-1,0),p.get(k+1,0))
            if R_t>0 and r<=R_t: c+=1
        sw[tn]=c
    d['sweep_violations']=sw
    out['chassis'][name]=d
json.dump(out,open('/home/user/audit/matrix_raw.json','w'),indent=1)
for k,v in out['chassis'].items(): print('C',k,json.dumps(v)[:600])
for k,v in out['turrets'].items(): print('T',k,json.dumps(v)[:500])
print('TEMP',out['temp_nodes'])
