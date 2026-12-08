"""
generate_3d_assets.py — Puruva Kids AI Adventure World
Generates all low-poly GLB 3D assets for 7 adventures + characters.
Uses pure Python struct packing to write valid binary glTF 2.0 (GLB) files.
No external 3D library required. Assets are kids-friendly, colored geometry.
"""

import struct, json, os, math

# ─── GLB Builder ─────────────────────────────────────────────────────────────

def _pack_f32(v): return struct.pack('<f', v)
def _pack_u16(v): return struct.pack('<H', v)
def _pack_u32(v): return struct.pack('<I', v)

def build_glb(vertices, indices, color_rgba=(0.4, 0.8, 0.3, 1.0), name="Mesh"):
    """
    Build a minimal valid GLB binary from a list of (x,y,z) vertex tuples
    and a flat list of triangle indices. Color is applied as a base material.
    Returns bytes.
    """
    # ── Vertex buffer ──────────────────────────────────────────────────────
    pos_data = b''.join(struct.pack('<fff', *v) for v in vertices)
    idx_data = b''.join(struct.pack('<H', i) for i in indices)
    # Pad to 4-byte boundaries
    def pad4(data):
        r = len(data) % 4
        return data + b'\x00' * ((4 - r) % 4)
    pos_data_p = pad4(pos_data)
    idx_data_p = pad4(idx_data)

    # Compute AABB
    xs = [v[0] for v in vertices]; ys = [v[1] for v in vertices]; zs = [v[2] for v in vertices]
    pos_min = [min(xs), min(ys), min(zs)]
    pos_max = [max(xs), max(ys), max(zs)]

    # ── BIN chunk ──────────────────────────────────────────────────────────
    # Layout: [positions | indices]
    pos_offset = 0
    idx_offset = len(pos_data_p)
    bin_data = pos_data_p + idx_data_p

    # ── JSON chunk ─────────────────────────────────────────────────────────
    gltf_dict = {
        "asset": {"version": "2.0", "generator": "Puruva-AssetGen-1.0"},
        "scene": 0,
        "scenes": [{"nodes": [0], "name": "Scene"}],
        "nodes": [{"mesh": 0, "name": name}],
        "meshes": [{
            "name": name,
            "primitives": [{
                "attributes": {"POSITION": 0},
                "indices": 1,
                "material": 0,
                "mode": 4
            }]
        }],
        "materials": [{
            "name": "Mat_" + name,
            "pbrMetallicRoughness": {
                "baseColorFactor": list(color_rgba),
                "metallicFactor": 0.0,
                "roughnessFactor": 0.85
            },
            "doubleSided": True
        }],
        "accessors": [
            {
                "bufferView": 0,
                "componentType": 5126,  # FLOAT
                "count": len(vertices),
                "type": "VEC3",
                "min": pos_min,
                "max": pos_max
            },
            {
                "bufferView": 1,
                "componentType": 5123,  # UNSIGNED_SHORT
                "count": len(indices),
                "type": "SCALAR"
            }
        ],
        "bufferViews": [
            {"buffer": 0, "byteOffset": pos_offset, "byteLength": len(pos_data), "target": 34962},  # ARRAY_BUFFER
            {"buffer": 0, "byteOffset": idx_offset, "byteLength": len(idx_data), "target": 34963}   # ELEMENT_ARRAY_BUFFER
        ],
        "buffers": [{"byteLength": len(bin_data)}]
    }
    json_bytes = json.dumps(gltf_dict, separators=(',', ':')).encode('utf-8')
    json_bytes_p = pad4(json_bytes)

    # ── GLB Header + Chunks ───────────────────────────────────────────────
    # Chunk types
    CHUNK_JSON = 0x4E4F534A  # 'JSON'
    CHUNK_BIN  = 0x004E4942  # 'BIN\0'

    json_chunk  = _pack_u32(len(json_bytes_p)) + _pack_u32(CHUNK_JSON) + json_bytes_p
    bin_chunk   = _pack_u32(len(bin_data))     + _pack_u32(CHUNK_BIN)  + bin_data
    total_len   = 12 + len(json_chunk) + len(bin_chunk)

    header = b'glTF' + _pack_u32(2) + _pack_u32(total_len)
    return header + json_chunk + bin_chunk


# ─── Primitive Shapes ─────────────────────────────────────────────────────────

def box(w=1.0, h=1.0, d=1.0, cx=0.0, cy=0.0, cz=0.0):
    """Axis-aligned box centered at cx,cy+h/2,cz."""
    hx, hy, hz = w/2, h/2, d/2
    x0, x1 = cx - hx, cx + hx
    y0, y1 = cy,       cy + h
    z0, z1 = cz - hz, cz + hz
    verts = [
        (x0,y0,z0),(x1,y0,z0),(x1,y1,z0),(x0,y1,z0),  # front
        (x0,y0,z1),(x1,y0,z1),(x1,y1,z1),(x0,y1,z1),  # back
    ]
    idx = [
        0,1,2, 2,3,0,  # front
        5,4,7, 7,6,5,  # back
        4,0,3, 3,7,4,  # left
        1,5,6, 6,2,1,  # right
        3,2,6, 6,7,3,  # top
        4,5,1, 1,0,4,  # bottom
    ]
    return verts, idx


def cylinder(r=0.5, h=1.0, segs=8, cx=0.0, cy=0.0, cz=0.0):
    """Low-poly cylinder."""
    verts, idx = [], []
    # Bottom center
    verts.append((cx, cy, cz))
    bc = 0
    # Top center
    verts.append((cx, cy + h, cz))
    tc = 1
    base = 2
    for i in range(segs):
        angle = 2 * math.pi * i / segs
        verts.append((cx + r * math.cos(angle), cy,     cz + r * math.sin(angle)))
        verts.append((cx + r * math.cos(angle), cy + h, cz + r * math.sin(angle)))
    for i in range(segs):
        b0 = base + i*2;     b1 = base + ((i+1)%segs)*2
        t0 = base + i*2 + 1; t1 = base + ((i+1)%segs)*2 + 1
        idx += [bc, b1, b0]          # bottom
        idx += [tc, t0, t1]          # top
        idx += [b0, b1, t1, t1, t0, b0]  # sides
    return verts, idx


def sphere(r=0.5, segs=6, rings=5, cx=0.0, cy=0.0, cz=0.0):
    """Low-poly sphere."""
    verts, idx = [], []
    for ri in range(rings+1):
        phi = math.pi * ri / rings
        for si in range(segs):
            theta = 2 * math.pi * si / segs
            x = cx + r * math.sin(phi) * math.cos(theta)
            y = cy + r * math.cos(phi) + r
            z = cz + r * math.sin(phi) * math.sin(theta)
            verts.append((x, y, z))
    for ri in range(rings):
        for si in range(segs):
            a = ri * segs + si
            b = ri * segs + (si+1) % segs
            c = (ri+1) * segs + si
            d = (ri+1) * segs + (si+1) % segs
            idx += [a, b, d, d, c, a]
    return verts, idx


def cone(r=0.5, h=1.0, segs=8, cx=0.0, cy=0.0, cz=0.0):
    """Low-poly cone."""
    verts, idx = [], []
    tip = 0; verts.append((cx, cy+h, cz))
    base_c = 1; verts.append((cx, cy, cz))
    base = 2
    for i in range(segs):
        angle = 2 * math.pi * i / segs
        verts.append((cx + r * math.cos(angle), cy, cz + r * math.sin(angle)))
    for i in range(segs):
        b0 = base + i; b1 = base + (i+1) % segs
        idx += [tip, b0, b1]
        idx += [base_c, b1, b0]
    return verts, idx


def merge(*mesh_list):
    """Merge multiple (verts, indices) meshes into one."""
    all_v, all_i = [], []
    offset = 0
    for verts, idxs in mesh_list:
        all_v.extend(verts)
        all_i.extend(i + offset for i in idxs)
        offset += len(verts)
    return all_v, all_i


def translate(verts, dx, dy, dz):
    return [(x+dx, y+dy, z+dz) for x, y, z in verts]


def scale_verts(verts, sx, sy=None, sz=None):
    if sy is None: sy = sx
    if sz is None: sz = sx
    return [(x*sx, y*sy, z*sz) for x, y, z in verts]


# ─── Save Helper ──────────────────────────────────────────────────────────────

def save(path, verts, idx, color):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = build_glb(verts, idx, color, name=os.path.splitext(os.path.basename(path))[0])
    with open(path, 'wb') as f:
        f.write(data)
    print(f"  OK {path}  ({len(verts)}v, {len(idx)//3}t)")


# ─── Asset Definitions ───────────────────────────────────────────────────────

BASE = r"d:\Antigravity\WorkSpaceCallingAgent\godot\assets\3d"

def gen_all():
    # ── Characters ────────────────────────────────────────────────────────
    print("\n[Characters]")
    # Player kid: body + head + limbs
    body = box(0.5, 0.7, 0.3, 0, 0.7, 0); body_v, body_i = body
    head = sphere(0.22, 6, 4, 0, 1.4, 0); head_v, head_i = head
    cap  = cone(0.25, 0.18, 6, 0, 1.61, 0); cap_v, cap_i = cap
    la   = box(0.12, 0.55, 0.12, -0.32, 0.75, 0); la_v, la_i = la
    ra   = box(0.12, 0.55, 0.12,  0.32, 0.75, 0); ra_v, ra_i = ra
    ll   = box(0.15, 0.6, 0.15, -0.13, 0.05, 0); ll_v, ll_i = ll
    rl   = box(0.15, 0.6, 0.15,  0.13, 0.05, 0); rl_v, rl_i = rl
    pv, pi = merge((body_v, body_i),(head_v,head_i),(cap_v,cap_i),(la_v,la_i),(ra_v,ra_i),(ll_v,ll_i),(rl_v,rl_i))
    save(f"{BASE}/characters/player.glb", pv, pi, (0.95, 0.75, 0.5, 1.0))
    # Puruva — same but teal outfit
    pv2 = pv; pi2 = pi
    save(f"{BASE}/characters/puruva.glb", pv2, pi2, (0.2, 0.7, 0.8, 1.0))

    # ── Jungle ────────────────────────────────────────────────────────────
    print("\n[Jungle]")
    # Tree: trunk + canopy
    trunk_v, trunk_i = cylinder(0.2, 2.0, 7, 0, 0, 0)
    canopy_v, canopy_i = sphere(1.1, 7, 5, 0, 2.0, 0)
    tv, ti = merge((trunk_v, trunk_i), (canopy_v, canopy_i))
    save(f"{BASE}/jungle/jungle_tree.glb", tv, ti, (0.15, 0.55, 0.15, 1.0))

    # Rock: squashed sphere
    rv, ri = sphere(0.6, 6, 4, 0, 0, 0)
    rv = scale_verts(rv, 1.0, 0.55, 1.3)
    save(f"{BASE}/jungle/jungle_rock.glb", rv, ri, (0.55, 0.52, 0.48, 1.0))

    # Wooden bridge: deck + 2 rails
    deck_v, deck_i = box(3.5, 0.1, 1.2, 0, 0, 0)
    lrail_v, lrail_i = box(3.5, 0.5, 0.08, 0, 0.1, -0.56)
    rrail_v, rrail_i = box(3.5, 0.5, 0.08, 0, 0.1,  0.56)
    # Posts
    p1v, p1i = cylinder(0.07, 0.55, 5, -1.5, 0, -0.56)
    p2v, p2i = cylinder(0.07, 0.55, 5,  0.0, 0, -0.56)
    p3v, p3i = cylinder(0.07, 0.55, 5,  1.5, 0, -0.56)
    p4v, p4i = cylinder(0.07, 0.55, 5, -1.5, 0,  0.56)
    p5v, p5i = cylinder(0.07, 0.55, 5,  0.0, 0,  0.56)
    p6v, p6i = cylinder(0.07, 0.55, 5,  1.5, 0,  0.56)
    bv, bi = merge((deck_v,deck_i),(lrail_v,lrail_i),(rrail_v,rrail_i),
                   (p1v,p1i),(p2v,p2i),(p3v,p3i),(p4v,p4i),(p5v,p5i),(p6v,p6i))
    save(f"{BASE}/jungle/wooden_bridge.glb", bv, bi, (0.65, 0.42, 0.2, 1.0))

    # Mystery box: base + lid + lock
    mbox_v, mbox_i = box(0.8, 0.5, 0.6, 0, 0, 0)
    lid_v, lid_i = box(0.8, 0.15, 0.6, 0, 0.5, 0)
    lock_v, lock_i = cylinder(0.08, 0.12, 6, 0, 0.52, -0.31)
    mbv, mbi = merge((mbox_v,mbox_i),(lid_v,lid_i),(lock_v,lock_i))
    save(f"{BASE}/jungle/mystery_box.glb", mbv, mbi, (0.55, 0.38, 0.15, 1.0))

    # Cave entrance: arch = 3 boxes forming doorway
    lp_v, lp_i = box(0.5, 2.0, 0.6,  -1.25, 0, 0)
    rp_v, rp_i = box(0.5, 2.0, 0.6,   1.25, 0, 0)
    top_v, top_i= box(2.5, 0.5, 0.6,   0.0, 2.0, 0)
    cv, ci = merge((lp_v,lp_i),(rp_v,rp_i),(top_v,top_i))
    save(f"{BASE}/jungle/cave_entrance.glb", cv, ci, (0.35, 0.32, 0.3, 1.0))

    # Baby elephant: body + head + legs + trunk
    eb_v, eb_i = sphere(0.55, 7, 5, 0, 0.55, 0)
    eh_v, eh_i = sphere(0.35, 6, 4, 0, 1.18, -0.35)
    tr_v, tr_i = cylinder(0.07, 0.55, 5, 0, 0.85, -0.65)
    el1_v,el1_i= box(0.2,0.5,0.2, -0.3, 0, -0.2)
    el2_v,el2_i= box(0.2,0.5,0.2,  0.3, 0, -0.2)
    el3_v,el3_i= box(0.2,0.5,0.2, -0.3, 0,  0.2)
    el4_v,el4_i= box(0.2,0.5,0.2,  0.3, 0,  0.2)
    ev, ei = merge((eb_v,eb_i),(eh_v,eh_i),(tr_v,tr_i),(el1_v,el1_i),(el2_v,el2_i),(el3_v,el3_i),(el4_v,el4_i))
    save(f"{BASE}/jungle/elephant_calf.glb", ev, ei, (0.75, 0.72, 0.7, 1.0))

    # Monkey: body + head + tail
    mb_v, mb_i = sphere(0.28, 6, 4, 0, 0.6, 0)
    mh_v, mh_i = sphere(0.22, 6, 4, 0, 1.05, 0)
    mt_v, mt_i = cylinder(0.06, 0.8, 5, -0.1, 0.2, 0)
    mnkv, mnki = merge((mb_v,mb_i),(mh_v,mh_i),(mt_v,mt_i))
    save(f"{BASE}/jungle/monkey.glb", mnkv, mnki, (0.6, 0.42, 0.25, 1.0))

    # Crystal flower: tall hexagonal crystal
    cr_v, cr_i = cylinder(0.18, 1.2, 6, 0, 0, 0)
    tip_v, tip_i = cone(0.18, 0.5, 6, 0, 1.2, 0)
    crv, cri = merge((cr_v,cr_i),(tip_v,tip_i))
    save(f"{BASE}/jungle/crystal_flower.glb", crv, cri, (0.5, 0.9, 1.0, 1.0))

    # ── Space ─────────────────────────────────────────────────────────────
    print("\n[Space]")
    # Rocket: cylinder body + cone nose + fins
    rb_v, rb_i = cylinder(0.4, 2.0, 8, 0, 0, 0)
    rn_v, rn_i = cone(0.4, 1.0, 8, 0, 2.0, 0)
    rf1_v,rf1_i= box(0.08, 0.6, 0.5, -0.42, 0, 0)
    rf2_v,rf2_i= box(0.08, 0.6, 0.5,  0.42, 0, 0)
    rf3_v,rf3_i= box(0.5, 0.6, 0.08,  0, 0, -0.42)
    rkv, rki = merge((rb_v,rb_i),(rn_v,rn_i),(rf1_v,rf1_i),(rf2_v,rf2_i),(rf3_v,rf3_i))
    save(f"{BASE}/space/rocket.glb", rkv, rki, (0.95, 0.25, 0.2, 1.0))

    # Planet Earth
    pe_v, pe_i = sphere(1.2, 8, 6, 0, 0, 0)
    save(f"{BASE}/space/planet_earth.glb", pe_v, pe_i, (0.2, 0.45, 0.9, 1.0))

    # Planet Mars
    pm_v, pm_i = sphere(0.9, 8, 6, 0, 0, 0)
    save(f"{BASE}/space/planet_mars.glb", pm_v, pm_i, (0.85, 0.35, 0.2, 1.0))

    # Planet Saturn (sphere + ring disk)
    ps_v, ps_i = sphere(1.0, 8, 6, 0, 0, 0)
    ring_v, ring_i = cylinder(2.0, 0.06, 12, 0, -0.03, 0)
    sat_v, sat_i = merge((ps_v,ps_i),(ring_v,ring_i))
    save(f"{BASE}/space/planet_saturn.glb", sat_v, sat_i, (0.9, 0.78, 0.5, 1.0))

    # Asteroid (irregular-looking box+sphere merge)
    av1, ai1 = sphere(0.45, 5, 4, 0, 0, 0)
    av1_s = scale_verts(av1, 1.3, 0.75, 1.1)
    save(f"{BASE}/space/asteroid.glb", av1_s, ai1, (0.45, 0.42, 0.4, 1.0))

    # Energy beacon: column + crystal top
    bc1_v, bc1_i = cylinder(0.15, 1.5, 6, 0, 0, 0)
    bc2_v, bc2_i = cone(0.25, 0.6, 6, 0, 1.5, 0)
    bev, bei = merge((bc1_v,bc1_i),(bc2_v,bc2_i))
    save(f"{BASE}/space/energy_beacon.glb", bev, bei, (0.9, 0.8, 0.1, 1.0))

    # Space station: central module + solar panels
    sm_v, sm_i = box(1.2, 0.8, 1.0, 0, 0, 0)
    sp1_v,sp1_i= box(1.8, 0.05, 0.6, -1.5, 0.38, 0)
    sp2_v,sp2_i= box(1.8, 0.05, 0.6,  1.5, 0.38, 0)
    ssv, ssi = merge((sm_v,sm_i),(sp1_v,sp1_i),(sp2_v,sp2_i))
    save(f"{BASE}/space/space_station.glb", ssv, ssi, (0.7, 0.72, 0.75, 1.0))

    # ── Zoo ───────────────────────────────────────────────────────────────
    print("\n[Zoo]")
    # Zoo gate: two pillars + arch top
    zg_l_v, zg_l_i = box(0.5, 3.0, 0.5, -2.0, 0, 0)
    zg_r_v, zg_r_i = box(0.5, 3.0, 0.5,  2.0, 0, 0)
    zg_t_v, zg_t_i = box(4.0, 0.5, 0.5,  0.0, 3.0, 0)
    zgv, zgi = merge((zg_l_v,zg_l_i),(zg_r_v,zg_r_i),(zg_t_v,zg_t_i))
    save(f"{BASE}/zoo/zoo_gate.glb", zgv, zgi, (0.95, 0.72, 0.1, 1.0))

    # Lion: body + head + mane
    lb_v, lb_i = sphere(0.55, 7, 5, 0, 0.55, 0)
    lh_v, lh_i = sphere(0.35, 7, 5, 0, 1.18, -0.3)
    lm_v, lm_i = sphere(0.45, 6, 4, 0, 1.18, -0.3)  # mane = bigger sphere
    lov, loi = merge((lb_v,lb_i),(lh_v,lh_i),(lm_v,lm_i))
    save(f"{BASE}/zoo/lion.glb", lov, loi, (0.9, 0.65, 0.2, 1.0))

    # Deer: body + head + antlers
    deb_v, deb_i = sphere(0.4, 7, 5, 0, 0.6, 0)
    deh_v, deh_i = sphere(0.22, 6, 4, 0, 1.1, -0.28)
    da1_v, da1_i = cylinder(0.04, 0.5, 4, -0.12, 1.3, -0.1)
    da2_v, da2_i = cylinder(0.04, 0.5, 4,  0.12, 1.3, -0.1)
    dev, dei = merge((deb_v,deb_i),(deh_v,deh_i),(da1_v,da1_i),(da2_v,da2_i))
    save(f"{BASE}/zoo/deer.glb", dev, dei, (0.75, 0.55, 0.35, 1.0))

    # Fence post with horizontal rails
    fp_v, fp_i = cylinder(0.06, 1.2, 5, 0, 0, 0)
    fr_v, fr_i = box(3.0, 0.08, 0.08, 0, 0.8, 0)
    fr2_v, fr2_i = box(3.0, 0.08, 0.08, 0, 0.4, 0)
    fev, fei = merge((fp_v,fp_i),(fr_v,fr_i),(fr2_v,fr2_i))
    save(f"{BASE}/zoo/fence_wood.glb", fev, fei, (0.7, 0.5, 0.25, 1.0))

    # Safari acacia tree: slim trunk + flat wide canopy
    st_v, st_i = cylinder(0.12, 1.8, 6, 0, 0, 0)
    sc_v, sc_i = sphere(1.0, 7, 3, 0, 1.8, 0)
    sc = scale_verts(sc_v, 1.8, 0.45, 1.8)
    stv, sti = merge((st_v,st_i),(sc,sc_i))
    save(f"{BASE}/zoo/safari_tree.glb", stv, sti, (0.25, 0.55, 0.15, 1.0))

    # ── Science World ──────────────────────────────────────────────────────
    print("\n[Science]")
    # Microscope: base + neck + eyepiece
    ms_b_v, ms_b_i = box(0.9, 0.12, 0.6, 0, 0, 0)
    ms_n_v, ms_n_i = cylinder(0.08, 1.2, 6, 0, 0.12, 0)
    ms_e_v, ms_e_i = cylinder(0.15, 0.35, 6, 0, 1.32, 0.2)
    msv, msi = merge((ms_b_v,ms_b_i),(ms_n_v,ms_n_i),(ms_e_v,ms_e_i))
    save(f"{BASE}/science/microscope.glb", msv, msi, (0.2, 0.3, 0.8, 1.0))

    # Lab flask: cylinder body + cone neck
    lf_b_v, lf_b_i = sphere(0.35, 7, 5, 0, 0.35, 0)
    lf_n_v, lf_n_i = cylinder(0.1, 0.5, 6, 0, 0.65, 0)
    lfv, lfi = merge((lf_b_v,lf_b_i),(lf_n_v,lf_n_i))
    save(f"{BASE}/science/lab_flask.glb", lfv, lfi, (0.4, 0.9, 0.3, 1.0))

    # Atom model: central sphere + 3 ring orbits
    at_c_v, at_c_i = sphere(0.2, 6, 4, 0, 0, 0)
    at_r1_v,at_r1_i= cylinder(0.7, 0.04, 12, 0, -0.02, 0)
    at_r2_v,at_r2_i= cylinder(0.7, 0.04, 12, 0, -0.02, 0)
    at_r2_v = [(z, y, x) for x, y, z in at_r2_v]  # rotate 90 deg
    at_r3_v,at_r3_i= cylinder(0.7, 0.04, 12, 0, -0.02, 0)
    at_r3_v = [(x, z, y) for x, y, z in at_r3_v]  # rotate another axis
    atv, ati = merge((at_c_v,at_c_i),(at_r1_v,at_r1_i),(at_r2_v,at_r2_i),(at_r3_v,at_r3_i))
    save(f"{BASE}/science/atom_model.glb", atv, ati, (0.9, 0.5, 0.1, 1.0))

    # Robot buddy: boxy body + round head + arms
    rob_b_v, rob_b_i = box(0.6, 0.7, 0.4, 0, 0.5, 0)
    rob_h_v, rob_h_i = box(0.5, 0.45, 0.4, 0, 1.2, 0)
    rob_la_v,rob_la_i= box(0.15, 0.5, 0.15, -0.42, 0.7, 0)
    rob_ra_v,rob_ra_i= box(0.15, 0.5, 0.15,  0.42, 0.7, 0)
    rob_ll_v,rob_ll_i= box(0.18, 0.5, 0.18, -0.16, 0, 0)
    rob_rl_v,rob_rl_i= box(0.18, 0.5, 0.18,  0.16, 0, 0)
    robv, robi = merge((rob_b_v,rob_b_i),(rob_h_v,rob_h_i),(rob_la_v,rob_la_i),(rob_ra_v,rob_ra_i),(rob_ll_v,rob_ll_i),(rob_rl_v,rob_rl_i))
    save(f"{BASE}/science/robot_buddy.glb", robv, robi, (0.6, 0.75, 0.9, 1.0))

    # Lab table: flat top + 4 legs
    lt_top_v, lt_top_i = box(2.0, 0.1, 1.0, 0, 0.9, 0)
    lt_l1_v,lt_l1_i= box(0.1, 0.9, 0.1, -0.9, 0, -0.4)
    lt_l2_v,lt_l2_i= box(0.1, 0.9, 0.1,  0.9, 0, -0.4)
    lt_l3_v,lt_l3_i= box(0.1, 0.9, 0.1, -0.9, 0,  0.4)
    lt_l4_v,lt_l4_i= box(0.1, 0.9, 0.1,  0.9, 0,  0.4)
    ltv, lti = merge((lt_top_v,lt_top_i),(lt_l1_v,lt_l1_i),(lt_l2_v,lt_l2_i),(lt_l3_v,lt_l3_i),(lt_l4_v,lt_l4_i))
    save(f"{BASE}/science/lab_table.glb", ltv, lti, (0.9, 0.9, 0.95, 1.0))

    # ── Museum ─────────────────────────────────────────────────────────────
    print("\n[Museum]")
    # Dino skull: big oval + jawbone box
    ds_skull_v, ds_skull_i = sphere(0.6, 8, 6, 0, 0.6, 0)
    ds_skull_v = scale_verts(ds_skull_v, 1.5, 1.0, 1.0)
    ds_jaw_v, ds_jaw_i = box(1.1, 0.25, 0.55, 0, 0.0, -0.2)
    dsv, dsi = merge((ds_skull_v,ds_skull_i),(ds_jaw_v,ds_jaw_i))
    save(f"{BASE}/museum/dino_skull.glb", dsv, dsi, (0.88, 0.82, 0.65, 1.0))

    # Ancient urn: wide sphere body + narrow cylinder neck + rim
    urn_b_v, urn_b_i = sphere(0.5, 7, 5, 0, 0.5, 0)
    urn_n_v, urn_n_i = cylinder(0.18, 0.5, 7, 0, 0.98, 0)
    urn_rim_v, urn_rim_i = cylinder(0.26, 0.1, 7, 0, 1.47, 0)
    urnv, urni = merge((urn_b_v,urn_b_i),(urn_n_v,urn_n_i),(urn_rim_v,urn_rim_i))
    save(f"{BASE}/museum/ancient_urn.glb", urnv, urni, (0.85, 0.65, 0.15, 1.0))

    # Museum pillar
    mp_base_v, mp_base_i = box(1.0, 0.3, 1.0, 0, 0, 0)
    mp_col_v, mp_col_i = cylinder(0.35, 3.5, 8, 0, 0.3, 0)
    mp_cap_v, mp_cap_i = box(1.0, 0.3, 1.0, 0, 3.8, 0)
    mpv, mpi = merge((mp_base_v,mp_base_i),(mp_col_v,mp_col_i),(mp_cap_v,mp_cap_i))
    save(f"{BASE}/museum/museum_pillar.glb", mpv, mpi, (0.92, 0.88, 0.82, 1.0))

    # Display case: 5 thin glass box panels
    dc_bot_v, dc_bot_i = box(1.0, 0.06, 0.8, 0, 0, 0)
    dc_top_v, dc_top_i = box(1.0, 0.06, 0.8, 0, 1.2, 0)
    dc_f_v, dc_f_i = box(1.0, 1.14, 0.04, 0, 0.06, -0.38)
    dc_b_v, dc_b_i = box(1.0, 1.14, 0.04, 0, 0.06,  0.38)
    dc_l_v, dc_l_i = box(0.04, 1.14, 0.8, -0.48, 0.06, 0)
    dc_r_v, dc_r_i = box(0.04, 1.14, 0.8,  0.48, 0.06, 0)
    dcv, dci = merge((dc_bot_v,dc_bot_i),(dc_top_v,dc_top_i),(dc_f_v,dc_f_i),(dc_b_v,dc_b_i),(dc_l_v,dc_l_i),(dc_r_v,dc_r_i))
    save(f"{BASE}/museum/display_case.glb", dcv, dci, (0.75, 0.9, 0.95, 0.7))

    # Dino ribs: 5 arched boxes
    all_rib_v, all_rib_i = [], []
    for i in range(5):
        rv_, ri_ = box(0.06, 0.8, 0.6, (i-2)*0.35, 0.8, 0)
        all_rib_v.extend(rv_); all_rib_i.extend(j + len(all_rib_v) - len(rv_) for j in ri_)
    save(f"{BASE}/museum/dino_ribs.glb", all_rib_v, all_rib_i, (0.88, 0.82, 0.65, 1.0))

    # ── Water Park ─────────────────────────────────────────────────────────
    print("\n[Water Park]")
    # Water slide: curved cylinder approximated as stacked rotated segments
    segs_ws = []
    for i in range(8):
        angle = math.pi * 0.5 * i / 7
        px = math.sin(angle) * 2.0
        py = math.cos(angle) * 2.0
        seg_v, seg_i = cylinder(0.4, 0.35, 7, px, py, 0)
        segs_ws.append((seg_v, seg_i))
    wsv, wsi = merge(*segs_ws)
    save(f"{BASE}/waterpark/water_slide.glb", wsv, wsi, (0.1, 0.7, 0.9, 1.0))

    # Pool ring: torus approximated as 12 spheres in a circle
    ring_s = []
    for i in range(12):
        angle = 2 * math.pi * i / 12
        px = math.cos(angle) * 0.7; pz = math.sin(angle) * 0.7
        sv, si = sphere(0.18, 5, 3, px, 0.18, pz)
        ring_s.append((sv, si))
    prv, pri = merge(*ring_s)
    save(f"{BASE}/waterpark/pool_ring.glb", prv, pri, (1.0, 0.4, 0.1, 1.0))

    # Water fountain: basin + stem + nozzle
    basin_v, basin_i = cylinder(1.2, 0.3, 10, 0, 0, 0)
    stem_v, stem_i = cylinder(0.1, 1.2, 6, 0, 0.3, 0)
    nozzle_v, nozzle_i = sphere(0.18, 6, 4, 0, 1.5, 0)
    wfv, wfi = merge((basin_v,basin_i),(stem_v,stem_i),(nozzle_v,nozzle_i))
    save(f"{BASE}/waterpark/water_fountain.glb", wfv, wfi, (0.35, 0.7, 1.0, 1.0))

    # Sun umbrella: flat disk canopy + pole
    ucanopy_v, ucanopy_i = cylinder(1.4, 0.08, 10, 0, 2.0, 0)
    upole_v, upole_i = cylinder(0.05, 2.0, 5, 0, 0, 0)
    uv, ui = merge((ucanopy_v,ucanopy_i),(upole_v,upole_i))
    save(f"{BASE}/waterpark/sun_umbrella.glb", uv, ui, (0.95, 0.2, 0.35, 1.0))

    # ── India ──────────────────────────────────────────────────────────────
    print("\n[India]")
    # India Gate: two pillars + arch/top beam
    ig_l_v, ig_l_i = box(1.5, 7.0, 1.5, -3.5, 0, 0)
    ig_r_v, ig_r_i = box(1.5, 7.0, 1.5,  3.5, 0, 0)
    ig_t_v, ig_t_i = box(8.0, 2.0, 1.5,  0.0, 7.0, 0)
    ig_arch_v, ig_arch_i = sphere(2.5, 8, 4, 0, 5.0, 0)
    ig_arch_v = scale_verts(ig_arch_v, 1.0, 0.6, 0.5)
    igv, igi = merge((ig_l_v,ig_l_i),(ig_r_v,ig_r_i),(ig_t_v,ig_t_i),(ig_arch_v,ig_arch_i))
    save(f"{BASE}/india/india_gate.glb", igv, igi, (0.88, 0.72, 0.52, 1.0))

    # Taj Mahal: central dome + 4 minarets + platform base
    tm_base_v, tm_base_i = box(6.0, 1.0, 6.0, 0, 0, 0)
    tm_body_v, tm_body_i = box(3.5, 3.5, 3.5, 0, 1.0, 0)
    tm_dome_v, tm_dome_i = sphere(1.8, 8, 6, 0, 4.5, 0)
    m1v, m1i = cylinder(0.25, 4.5, 6, -2.5, 0, -2.5)
    m2v, m2i = cylinder(0.25, 4.5, 6,  2.5, 0, -2.5)
    m3v, m3i = cylinder(0.25, 4.5, 6, -2.5, 0,  2.5)
    m4v, m4i = cylinder(0.25, 4.5, 6,  2.5, 0,  2.5)
    mc1v,mc1i = cone(0.28, 0.7, 6, -2.5, 4.5, -2.5)
    mc2v,mc2i = cone(0.28, 0.7, 6,  2.5, 4.5, -2.5)
    mc3v,mc3i = cone(0.28, 0.7, 6, -2.5, 4.5,  2.5)
    mc4v,mc4i = cone(0.28, 0.7, 6,  2.5, 4.5,  2.5)
    tmv, tmi = merge((tm_base_v,tm_base_i),(tm_body_v,tm_body_i),(tm_dome_v,tm_dome_i),
                     (m1v,m1i),(m2v,m2i),(m3v,m3i),(m4v,m4i),
                     (mc1v,mc1i),(mc2v,mc2i),(mc3v,mc3i),(mc4v,mc4i))
    save(f"{BASE}/india/taj_mahal.glb", tmv, tmi, (0.96, 0.94, 0.9, 1.0))

    # Red Fort: fortified walls + towers
    rf_wall_l_v, rf_wall_l_i = box(0.8, 4.0, 8.0, -5.0, 0, 0)
    rf_wall_r_v, rf_wall_r_i = box(0.8, 4.0, 8.0,  5.0, 0, 0)
    rf_wall_f_v, rf_wall_f_i = box(10.0, 4.0, 0.8,  0, 0, -4.0)
    rf_wall_b_v, rf_wall_b_i = box(10.0, 4.0, 0.8,  0, 0,  4.0)
    rft1_v, rft1_i = cylinder(0.9, 5.5, 6, -5.0, 0, -4.0)
    rft2_v, rft2_i = cylinder(0.9, 5.5, 6,  5.0, 0, -4.0)
    rft3_v, rft3_i = cylinder(0.9, 5.5, 6, -5.0, 0,  4.0)
    rft4_v, rft4_i = cylinder(0.9, 5.5, 6,  5.0, 0,  4.0)
    rfv, rfi = merge((rf_wall_l_v,rf_wall_l_i),(rf_wall_r_v,rf_wall_r_i),
                     (rf_wall_f_v,rf_wall_f_i),(rf_wall_b_v,rf_wall_b_i),
                     (rft1_v,rft1_i),(rft2_v,rft2_i),(rft3_v,rft3_i),(rft4_v,rft4_i))
    save(f"{BASE}/india/red_fort.glb", rfv, rfi, (0.75, 0.25, 0.15, 1.0))

    # Ashok pillar: slim column + lion capital block
    ap_v, ap_i = cylinder(0.2, 5.0, 6, 0, 0, 0)
    ac_v, ac_i = box(0.6, 0.5, 0.6, 0, 5.0, 0)
    apv, api = merge((ap_v,ap_i),(ac_v,ac_i))
    save(f"{BASE}/india/ashok_pillar.glb", apv, api, (0.85, 0.78, 0.55, 1.0))

    # Peacock: body + fanned tail feathers
    pk_b_v, pk_b_i = sphere(0.3, 7, 5, 0, 0.55, 0)
    pk_h_v, pk_h_i = sphere(0.18, 6, 4, 0, 1.0, -0.2)
    pk_t_v, pk_t_i = sphere(0.5, 7, 4, 0, 0.6, 0.5)
    pk_t_v = scale_verts(pk_t_v, 2.0, 1.5, 0.2)
    pkv, pki = merge((pk_b_v,pk_b_i),(pk_h_v,pk_h_i),(pk_t_v,pk_t_i))
    save(f"{BASE}/india/peacock.glb", pkv, pki, (0.1, 0.55, 0.3, 1.0))

    print("\nAll 3D assets generated successfully!")


if __name__ == "__main__":
    gen_all()
