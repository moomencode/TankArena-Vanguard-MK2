import json, struct, sys, math

def load_glb(path):
    with open(path, 'rb') as f:
        data = f.read()
    magic, version, length = struct.unpack_from('<III', data, 0)
    assert magic == 0x46546C67, "not glb"
    off = 12
    js = None; binchunk = None
    while off < len(data):
        clen, ctype = struct.unpack_from('<II', data, off)
        chunk = data[off+8:off+8+clen]
        if ctype == 0x4E4F534A: js = json.loads(chunk.decode('utf-8'))
        elif ctype == 0x004E4942: binchunk = chunk
        off += 8 + clen
    return js, binchunk, version, length

def quat_to_mat(q):
    x,y,z,w = q
    return [
        [1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)],
        [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)],
        [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]]

def node_local(n):
    if 'matrix' in n:
        m = n['matrix']  # column-major 4x4
        M = [[m[c*4+r] for c in range(4)] for r in range(4)]
        return M
    t = n.get('translation', [0,0,0]); r = n.get('rotation', [0,0,0,1]); s = n.get('scale',[1,1,1])
    R = quat_to_mat(r)
    M = [[R[i][j]*s[j] for j in range(3)] + [t[i]] for i in range(3)] + [[0,0,0,1]]
    return M

def mul(A,B):
    return [[sum(A[i][k]*B[k][j] for k in range(4)) for j in range(4)] for i in range(4)]

def apply(M,p):
    x,y,z = p
    return [M[0][0]*x+M[0][1]*y+M[0][2]*z+M[0][3], M[1][0]*x+M[1][1]*y+M[1][2]*z+M[1][3], M[2][0]*x+M[2][1]*y+M[2][2]*z+M[2][3]]

def read_accessor_vec3(js, binchunk, idx):
    acc = js['accessors'][idx]
    bv = js['bufferViews'][acc['bufferView']]
    base = bv.get('byteOffset',0) + acc.get('byteOffset',0)
    stride = bv.get('byteStride', 12)
    out = []
    for i in range(acc['count']):
        out.append(struct.unpack_from('<fff', binchunk, base + i*stride))
    return out

def inspect(path, verbose=True):
    js, bn, ver, length = load_glb(path)
    nodes = js.get('nodes', [])
    parent = {}
    for i,n in enumerate(nodes):
        for c in n.get('children', []): parent[c] = i
    scenes = js.get('scenes', [])
    roots = scenes[js.get('scene',0)]['nodes'] if scenes else [i for i in range(len(nodes)) if i not in parent]
    worlds = {}
    def walk(i, pm):
        W = mul(pm, node_local(nodes[i])); worlds[i] = W
        for c in nodes[i].get('children', []): walk(c, W)
    I = [[1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,1]]
    for r in roots: walk(r, I)
    result = {'file': path, 'glTF_version': js['asset'].get('version'), 'generator': js['asset'].get('generator',''),
              'nodes': [], 'meshes': [], 'roots': roots, 'extensionsUsed': js.get('extensionsUsed', []),
              'materials': len(js.get('materials',[])), 'images': len(js.get('images',[]))}
    for i,n in enumerate(nodes):
        W = worlds.get(i)
        pos = [round(W[k][3],4) for k in range(3)] if W else None
        result['nodes'].append({'i': i, 'name': n.get('name'), 'mesh': n.get('mesh'), 'children': n.get('children', []),
            'translation': n.get('translation'), 'rotation': n.get('rotation'), 'scale': n.get('scale'), 'matrix': n.get('matrix'),
            'world_origin': pos, 'world_basis_cols': None if not W else [[round(W[r][c],4) for r in range(3)] for c in range(3)],
            'extras': n.get('extras')})
    # geometry: world-space AABB per mesh instance
    allmin = [1e9]*3; allmax = [-1e9]*3
    for i,n in enumerate(nodes):
        if 'mesh' not in n or i not in worlds: continue
        mesh = js['meshes'][n['mesh']]
        W = worlds[i]
        mn = [1e9]*3; mx = [-1e9]*3; nverts = 0
        for prim in mesh['primitives']:
            if 'POSITION' not in prim['attributes']: continue
            for p in read_accessor_vec3(js, bn, prim['attributes']['POSITION']):
                q = apply(W, p); nverts += 1
                for k in range(3):
                    mn[k] = min(mn[k], q[k]); mx[k] = max(mx[k], q[k])
                    allmin[k] = min(allmin[k], q[k]); allmax[k] = max(allmax[k], q[k])
        result['meshes'].append({'node': i, 'node_name': n.get('name'), 'mesh_name': mesh.get('name'), 'verts': nverts,
                                 'world_min': [round(v,4) for v in mn], 'world_max': [round(v,4) for v in mx]})
    result['scene_min'] = [round(v,4) for v in allmin]; result['scene_max'] = [round(v,4) for v in allmax]
    return result

if __name__ == '__main__':
    for p in sys.argv[1:]:
        r = inspect(p)
        print(json.dumps(r, indent=1))
