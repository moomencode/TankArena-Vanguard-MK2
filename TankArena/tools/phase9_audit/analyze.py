import json, math, glob, os, sys, re
sys.path.insert(0, '/home/user/audit')
from glb_inspect import load_glb, node_local, mul, apply, read_accessor_vec3

I = [[1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,1]]

def collect(path):
    js, bn, ver, length = load_glb(path)
    nodes = js['nodes']
    parent = {}
    for i, n in enumerate(nodes):
        for c in n.get('children', []): parent[c] = i
    roots = js['scenes'][js.get('scene', 0)]['nodes']
    worlds = {}
    def walk(i, pm):
        W = mul(pm, node_local(nodes[i])); worlds[i] = W
        for c in nodes[i].get('children', []): walk(c, W)
    for r in roots: walk(r, I)
    def ancestors(i):
        out = []
        while i in parent:
            i = parent[i]; out.append(nodes[i].get('name') or '')
        return out
    verts = []  # (x,y,z,node_index, owner_name_chain)
    for i, n in enumerate(nodes):
        if 'mesh' not in n: continue
        mesh = js['meshes'][n['mesh']]
        W = worlds[i]
        chain = [nodes[i].get('name') or ''] + ancestors(i)
        for prim in mesh['primitives']:
            if 'POSITION' not in prim['attributes']: continue
            for p in read_accessor_vec3(js, bn, prim['attributes']['POSITION']):
                q = apply(W, p)
                verts.append((q[0], q[1], q[2], i, chain))
    named = {}
    for i, n in enumerate(nodes):
        if n.get('name') and i in worlds:
            named.setdefault(n['name'], []).append({'i': i, 'world': [worlds[i][k][3] for k in range(3)], 'W': worlds[i]})
    return verts, named, nodes, js

def in_sub(chain, name):
    return name in chain

def stats(vs):
    if not vs: return None
    xs=[v[0] for v in vs]; ys=[v[1] for v in vs]; zs=[v[2] for v in vs]
    return {'n': len(vs), 'min': [round(min(xs),4), round(min(ys),4), round(min(zs),4)], 'max': [round(max(xs),4), round(max(ys),4), round(max(zs),4)],
            'mean': [round(sum(xs)/len(xs),4), round(sum(ys)/len(ys),4), round(sum(zs)/len(zs),4)]}

ANCHOR_Y = 1.94
KEEP_A = (1.15, 1.875)   # radius, above y
KEEP_B = (1.60, 2.00)

def chassis_metrics(path):
    verts, named, nodes, js = collect(path)
    name = os.path.basename(path)
    res = {'file': name}
    anc = named.get('TURRET_MOUNT_ANCHOR', [None])[0]
    res['anchor_world'] = [round(v,4) for v in anc['world']] if anc else None
    # interface subtree vertices
    iface = [v for v in verts if in_sub(v[4], 'TURRET_MOUNT_INTERFACE')]
    body = [v for v in verts if not in_sub(v[4], 'TURRET_MOUNT_INTERFACE')]
    res['interface_stats'] = stats(iface)
    rr = [math.hypot(v[0], v[2]) for v in iface]
    res['ring_r_min'] = round(min(rr),4) if rr else None
    res['ring_r_max'] = round(max(rr),4) if rr else None
    res['ring_y'] = [round(min(v[1] for v in iface),4), round(max(v[1] for v in iface),4)] if iface else None
    # ring fingerprint (rounded positions, sorted)
    import hashlib
    fp = hashlib.sha256(repr(sorted((round(v[0],4),round(v[1],4),round(v[2],4)) for v in iface)).encode()).hexdigest()[:14]
    res['interface_fingerprint'] = fp
    res['body_stats'] = stats(body)
    res['body_max_y'] = round(max(v[1] for v in body),4)
    res['body_nonIface_above_deck_count'] = sum(1 for v in body if v[1] > ANCHOR_Y)
    keepA = [v for v in body if math.hypot(v[0],v[2]) < KEEP_A[0] and v[1] > KEEP_A[1]]
    keepB = [v for v in body if math.hypot(v[0],v[2]) < KEEP_B[0] and v[1] > KEEP_B[1]]
    res['keepA_violations'] = len(keepA)
    res['keepA_max_y'] = round(max((v[1] for v in keepA), default=0),4)
    res['keepB_violations'] = len(keepB)
    res['keepB_max_y'] = round(max((v[1] for v in keepB), default=0),4)
    # forward features (chassis)
    fw = []; rw = []
    for nm, lst in named.items():
        if re.search(r'Headlight_Bezel|Front_Impact|Front_Tow|Front_Sensor|Front_Reflector', nm): fw.append((nm, round(lst[0]['world'][2],3)))
        if re.search(r'Rear_|Exhaust|Tail|Taillight', nm): rw.append((nm, round(lst[0]['world'][2],3)))
    res['front_features_z'] = fw[:6]; res['rear_features_z'] = rw[:6]
    fz = [z for _,z in fw]; rz=[z for _,z in rw]
    res['forward_axis_evidence'] = ('+Z' if (fz and rz and sum(fz)/len(fz) > sum(rz)/len(rz)) else ('-Z' if (fz and rz) else 'UNDETERMINED'))
    return res, body, iface

def turret_metrics(path):
    verts, named, nodes, js = collect(path)
    name = os.path.basename(path)
    res = {'file': name}
    base = [v for v in verts if in_sub(v[4], 'Mount_Base')]
    res['base_stats'] = stats(base)
    res['base_radius_max'] = round(max(math.hypot(v[0],v[2]) for v in base),4) if base else None
    res['base_center_xz'] = [round((min(v[0] for v in base)+max(v[0] for v in base))/2,4), round((min(v[2] for v in base)+max(v[2] for v in base))/2,4)] if base else None
    res['base_y'] = [round(min(v[1] for v in base),4), round(max(v[1] for v in base),4)] if base else None
    res['azimuth_pivot'] = named['Azimuth_Pivot'][0]['world'] if 'Azimuth_Pivot' in named else None
    res['azimuth_pivot_matrix'] = [round(x,4) for x in nodes[named['Azimuth_Pivot'][0]['i']].get('matrix',[])] if 'Azimuth_Pivot' in named else None
    ep = named.get('Weapon_Elevation_Pivot')
    res['elev_pivot_world'] = [round(x,4) for x in ep[0]['world']] if ep else None
    res['elev_pivot_matrix_rotation_identity'] = bool(ep) and nodes[ep[0]['i']].get('matrix',[0]*16)[:3] == [1,0,0] and False
    if ep:
        m = nodes[ep[0]['i']].get('matrix')
        res['elev_pivot_local_matrix'] = [round(x,4) for x in m] if m else None
    weap = [v for v in verts if in_sub(v[4], 'Weapon_Elevation_Pivot')]
    res['weapon_stats'] = stats(weap)
    housing = [v for v in verts if in_sub(v[4], 'Turret_Housing') and not in_sub(v[4], 'Weapon_Elevation_Pivot')]
    res['housing_stats'] = stats(housing)
    bar = [v for v in verts if in_sub(v[4], 'Weapon_Barrels')]
    res['barrel_stats'] = stats(bar)
    if bar:
        by = [v[1] for v in bar]; bz=[v[2] for v in bar]; bx=[v[0] for v in bar]
        res['barrel_center_xyz'] = [round((min(bx)+max(bx))/2,4), round((min(by)+max(by))/2,4), round((min(bz)+max(bz))/2,4)]
        res['barrel_z_range'] = [round(min(bz),4), round(max(bz),4)]
        res['barrel_y_range'] = [round(min(by),4), round(max(by),4)]
        res['barrel_x_range'] = [round(min(bx),4), round(max(bx),4)]
    # forward direction: sign of weapon extent along Z
    if weap:
        zmin = min(v[2] for v in weap); zmax = max(v[2] for v in weap)
        res['weapon_z_extent'] = [round(zmin,4), round(zmax,4)]
        res['weapon_forward_axis'] = '-Z' if abs(zmin) > abs(zmax) else '+Z'
        tip = [v for v in weap if abs(v[2]-zmin) < 0.01]
        res['muzzle_candidate_xyz'] = [round(sum(v[0] for v in tip)/len(tip),4), round(sum(v[1] for v in tip)/len(tip),4), round(zmin,4)] if tip else None
        res['muzzle_tip_vertex_count'] = len(tip)
    res['max_horizontal_radius'] = round(max(math.hypot(v[0],v[2]) for v in verts),4)
    res['max_height'] = round(max(v[1] for v in verts),4)
    res['min_height'] = round(min(v[1] for v in verts),4)
    res['all_vertices'] = len(verts)
    return res, verts

if __name__ == '__main__':
    root = '/home/user/sandbox/tankarena/TankArena/'
    chassis_files = sorted(glob.glob(root+'assets/enemies/chassis/*/Chassis_*.glb')) + [root+'assets/enemies/chassis/chassis_03_heavy/rev02/Vanguard_Heavy_Chassis_Revision_02.glb']
    turret_files = sorted(glob.glob(root+'assets/enemies/turrets/turret_*.glb')) + [root+'assets/enemies/turrets/temporary/temporary_enemy_turret.glb']
    out = {'chassis': [], 'turrets': []}
    cvert = {}
    for f in chassis_files:
        r, body, iface = chassis_metrics(f)
        out['chassis'].append(r)
        cvert[f] = body
    tvert = {}
    tm = {}
    for f in turret_files:
        r, verts = turret_metrics(f)
        out['turrets'].append(r); tvert[f] = verts
    # sweep interference: turret height-bin max radius vs chassis body vertices
    BIN = 0.02
    for tr, tf in zip(out['turrets'], turret_files):
        prof = {}
        for v in tvert[tf]:
            h = v[1] - ANCHOR_Y
            k = math.floor(h / BIN)
            prof[k] = max(prof.get(k, 0), math.hypot(v[0], v[2]))
        tr['sweep_profile_bins'] = len(prof)
        tr['sweep_max_radius'] = round(max(prof.values()),4)
        tr['_prof'] = prof
    for cr, cf in zip(out['chassis'], chassis_files):
        body = cvert[cf]
        for tr in out['turrets']:
            prof = tr['_prof']; cnt = 0; worst = 0
            for v in body:
                h = v[1] - ANCHOR_Y
                if h < -0.0 : continue
                k = math.floor(h / BIN)
                R = prof.get(k, 0)
                # include neighbour bin to be conservative
                R = max(R, prof.get(k-1,0), prof.get(k+1,0))
                r = math.hypot(v[0], v[2])
                if r <= R:
                    cnt += 1
            cr.setdefault('sweep_interference', {})[tr['file']] = cnt
    for tr in out['turrets']: tr.pop('_prof', None)
    json.dump(out, open('/home/user/audit/compat_raw.json','w'), indent=1)
    for c in out['chassis']:
        print(c['file'], 'anchor',c['anchor_world'],'ring r',c['ring_r_min'],c['ring_r_max'],'ring y',c['ring_y'],'fp',c['interface_fingerprint'],
              'bodyMaxY',c['body_max_y'],'keepA',c['keepA_violations'],'keepB',c['keepB_violations'],'fwd',c['forward_axis_evidence'], 'front',c['front_features_z'][:2],'rear',c['rear_features_z'][:2])
    for t in out['turrets']:
        print(t['file'], 'baseR',t['base_radius_max'],'baseC',t['base_center_xz'],'baseY',t['base_y'],'azim',t['azimuth_pivot'],'elev',t['elev_pivot_world'],'barrelC',t.get('barrel_center_xyz'),'zrange',t.get('barrel_z_range'),'fwd',t.get('weapon_forward_axis'),'muz',t.get('muzzle_candidate_xyz'),'maxR',t['max_horizontal_radius'],'maxH',t['max_height'])
