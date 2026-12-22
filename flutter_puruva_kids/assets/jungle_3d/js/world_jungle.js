// Jungle Mystery 3D Environment: Mountains, Waterfall, River, Bridge, Trees, Landmarks, Gems, Butterflies
import { buildNpc } from './characters.js';

export function buildJungleWorld(THREE, scene) {
  const jungleGroup = new THREE.Group();
  scene.add(jungleGroup);

  const ground = new THREE.Mesh(new THREE.CircleGeometry(56, 48), new THREE.MeshLambertMaterial({ color: 0x22c55e }));
  ground.rotation.x = -Math.PI / 2;
  ground.receiveShadow = true;
  scene.add(ground);

  // Mountains
  [
    [-28, -38, 12, 16, 0x475569], [-12, -42, 15, 22, 0x334155], [6, -44, 14, 20, 0x475569],
    [24, -40, 13, 18, 0x334155], [-36, -22, 10, 14, 0x475569], [36, -24, 11, 15, 0x334155],
  ].forEach(([mx, mz, r, h, col]) => {
    const mtn = new THREE.Mesh(new THREE.ConeGeometry(r, h, 7), new THREE.MeshLambertMaterial({ color: col }));
    mtn.position.set(mx, h / 2 - 0.5, mz);
    scene.add(mtn);
  });

  // Waterfall
  const cliff = new THREE.Mesh(new THREE.BoxGeometry(7, 9, 5), new THREE.MeshLambertMaterial({ color: 0x64748b }));
  cliff.position.set(-24, 4.5, -18);
  jungleGroup.add(cliff);

  const waterfallSheet = new THREE.Mesh(
    new THREE.PlaneGeometry(3.2, 8.6),
    new THREE.MeshPhongMaterial({ color: 0x38bdf8, emissive: 0x0284c7, emissiveIntensity: 0.35, transparent: true, opacity: 0.85, side: THREE.DoubleSide })
  );
  waterfallSheet.position.set(-20.4, 4.3, -18);
  waterfallSheet.rotation.y = Math.PI / 2;
  jungleGroup.add(waterfallSheet);

  const waterfallDrops = [];
  for (let i = 0; i < 16; i++) {
    const dr = new THREE.Mesh(new THREE.SphereGeometry(0.18, 6, 6), new THREE.MeshBasicMaterial({ color: 0xe0f2fe }));
    dr.position.set(-20.2, 0.5 + (i * 0.52), -19.2 + (i % 4) * 0.8);
    dr.userData = { speed: 4.5 + (i % 3) * 1.2 };
    jungleGroup.add(dr);
    waterfallDrops.push(dr);
  }

  // Birds
  const birds = [];
  for (let i = 0; i < 5; i++) {
    const bg = new THREE.Group();
    const bBody = new THREE.Mesh(new THREE.ConeGeometry(0.18, 0.5, 6), new THREE.MeshLambertMaterial({ color: [0xfef08a, 0x38bdf8, 0xf472b6, 0xfb923c, 0xa855f7][i] }));
    bBody.rotation.x = Math.PI / 2;
    bg.add(bBody);
    bg.userData = { radius: 10 + i * 2.5, angle: i * 1.3, height: 9 + (i % 3) * 1.5 };
    scene.add(bg);
    birds.push(bg);
  }

  // Paths
  const pathMat = new THREE.MeshLambertMaterial({ color: 0xd97706 });
  [[0, -2, 4, 10], [4, -8, 12, 3.6], [8, -17, 4, 15], [-6, -9, 10, 3.4], [-6, -24, 24, 3.6]].forEach(([x, z, w, d]) => {
    const p = new THREE.Mesh(new THREE.BoxGeometry(w, 0.08, d), pathMat);
    p.position.set(x, 0.03, z);
    p.receiveShadow = true;
    jungleGroup.add(p);
  });

  // River & Lotus & Bridge
  const river = new THREE.Mesh(new THREE.BoxGeometry(72, 0.12, 4.4), new THREE.MeshPhongMaterial({ color: 0x0ea5e9, shininess: 90 }));
  river.position.set(0, 0.04, -18);
  jungleGroup.add(river);

  const lotusGroup = new THREE.Group();
  for (let i = 0; i < 4; i++) {
    const pad = new THREE.Mesh(new THREE.CylinderGeometry(0.55, 0.55, 0.08, 12), new THREE.MeshLambertMaterial({ color: 0x16a34a }));
    pad.position.set(-4 + i * 2.2, 0.12, -17.8 + (i % 2) * 0.6);
    const fl = new THREE.Mesh(new THREE.ConeGeometry(0.28, 0.35, 6), new THREE.MeshBasicMaterial({ color: 0xf472b6 }));
    fl.position.y = 0.22; pad.add(fl);
    lotusGroup.add(pad);
  }
  jungleGroup.add(lotusGroup);

  const bridgeGroup = new THREE.Group();
  const bridgeBase = new THREE.Mesh(new THREE.BoxGeometry(4.6, 0.35, 5.4), new THREE.MeshLambertMaterial({ color: 0x92400e }));
  bridgeBase.position.set(8, 0.25, -18); bridgeBase.castShadow = true; bridgeGroup.add(bridgeBase);
  const bridgePlanks = [0xef4444, 0xfacc15, 0x22c55e].map((col, idx) => {
    const plank = new THREE.Mesh(new THREE.BoxGeometry(4.2, 0.14, 1.1), new THREE.MeshLambertMaterial({ color: col, transparent: true, opacity: 0.25 }));
    plank.position.set(8, 0.45, -16.4 - idx * 1.6);
    bridgeGroup.add(plank);
    return plank;
  });
  jungleGroup.add(bridgeGroup);

  // Swaying Trees & Flowers & Clouds
  const swayTrees = [];
  [
    [-7, -3, 1.1], [7, -4, 1.0], [-14, -13, 1.25], [14, -10, 1.2],
    [-18, -26, 1.3], [16, -24, 1.15], [3, -32, 1.4], [-14, -31, 1.0],
    [13, 3, 1.1], [-12, 4, 1.05], [-20, -4, 1.15], [20, -14, 1.2],
  ].forEach(([x, z, s]) => {
    const g = new THREE.Group();
    const trunk = new THREE.Mesh(new THREE.CylinderGeometry(0.28 * s, 0.42 * s, 2.4 * s, 8), new THREE.MeshLambertMaterial({ color: 0x78350f }));
    trunk.position.y = 1.2 * s; trunk.castShadow = true; g.add(trunk);
    const leaf1 = new THREE.Mesh(new THREE.ConeGeometry(1.6 * s, 2.4 * s, 8), new THREE.MeshLambertMaterial({ color: 0x16a34a }));
    leaf1.position.y = 2.8 * s; leaf1.castShadow = true; g.add(leaf1);
    const leaf2 = new THREE.Mesh(new THREE.ConeGeometry(1.2 * s, 2.0 * s, 8), new THREE.MeshLambertMaterial({ color: 0x4ade80 }));
    leaf2.position.y = 3.9 * s; g.add(leaf2);
    g.position.set(x, 0, z);
    scene.add(g); swayTrees.push(g);
  });

  const flowerCols = [0xf43f5e, 0xfacc15, 0xa855f7, 0xfb923c];
  for (let i = 0; i < 28; i++) {
    const fl = new THREE.Mesh(new THREE.DodecahedronGeometry(0.22), new THREE.MeshLambertMaterial({ color: flowerCols[i % flowerCols.length] }));
    fl.position.set((Math.sin(i * 7.3) * 20), 0.22, (Math.cos(i * 5.1) * 18) - 10);
    scene.add(fl);
  }

  const clouds = [];
  for (let i = 0; i < 5; i++) {
    const cg = new THREE.Group();
    const mat = new THREE.MeshLambertMaterial({ color: 0xffffff });
    [0, 1.2, -1.1].forEach((ox, idx) => {
      const b = new THREE.Mesh(new THREE.SphereGeometry(idx === 0 ? 1.5 : 1.1, 10, 10), mat);
      b.position.x = ox; cg.add(b);
    });
    cg.position.set(-18 + i * 9, 14 + (i % 2) * 2, -26 - (i % 3) * 4);
    scene.add(cg); clouds.push(cg);
  }

  // Landmarks
  const footprints = new THREE.Group();
  for (let i = 0; i < 4; i++) {
    const fp = new THREE.Mesh(new THREE.CylinderGeometry(0.26, 0.26, 0.05, 12), new THREE.MeshBasicMaterial({ color: 0xfde047 }));
    fp.position.set((i % 2 === 0 ? -0.32 : 0.32), 0.09, -i * 1.1);
    footprints.add(fp);
  }
  footprints.position.set(0, 0, -4);
  jungleGroup.add(footprints);

  const mangoTree = new THREE.Group();
  const mTrunk = new THREE.Mesh(new THREE.CylinderGeometry(0.42, 0.6, 2.8, 10), new THREE.MeshLambertMaterial({ color: 0x78350f }));
  mTrunk.position.y = 1.4; mTrunk.castShadow = true; mangoTree.add(mTrunk);
  const mCrown = new THREE.Mesh(new THREE.SphereGeometry(2.1, 14, 14), new THREE.MeshLambertMaterial({ color: 0x16a34a }));
  mCrown.position.y = 3.5; mCrown.castShadow = true; mangoTree.add(mCrown);
  for (let i = 0; i < 5; i++) {
    const mg = new THREE.Mesh(new THREE.SphereGeometry(0.24, 10, 10), new THREE.MeshPhongMaterial({ color: 0xfacc15, emissive: 0xeab308, emissiveIntensity: 0.3 }));
    const ang = (i / 5) * Math.PI * 2;
    mg.position.set(Math.cos(ang) * 1.4, 2.6 + (i % 2) * 0.5, Math.sin(ang) * 1.4);
    mangoTree.add(mg);
  }
  mangoTree.position.set(-10, 0, -9);
  jungleGroup.add(mangoTree);

  const deer = new THREE.Group();
  const dBody = new THREE.Mesh(new THREE.BoxGeometry(0.7, 0.55, 1.15), new THREE.MeshLambertMaterial({ color: 0xd97706 }));
  dBody.position.y = 0.7; deer.add(dBody);
  const dNeck = new THREE.Mesh(new THREE.CylinderGeometry(0.14, 0.18, 0.6, 8), new THREE.MeshLambertMaterial({ color: 0xd97706 }));
  dNeck.position.set(0, 1.1, 0.45); deer.add(dNeck);
  const dHead = new THREE.Mesh(new THREE.SphereGeometry(0.24, 10, 10), new THREE.MeshLambertMaterial({ color: 0xf59e0b }));
  dHead.position.set(0, 1.4, 0.58); deer.add(dHead);
  deer.position.set(-7.5, 0, -14.5);
  jungleGroup.add(deer);

  const monkey = buildNpc(THREE, 0x92400e, 0xd97706, 0x10b981);
  monkey.scale.set(0.85, 0.85, 0.85);
  monkey.position.set(8, 0, -10);
  jungleGroup.add(monkey);

  const riverSign = new THREE.Mesh(new THREE.BoxGeometry(1.1, 1.3, 0.3), new THREE.MeshLambertMaterial({ color: 0xec4899 }));
  riverSign.position.set(2.0, 0.7, -15.2);
  jungleGroup.add(riverSign);

  const bridgeSign = new THREE.Group();
  const post = new THREE.Mesh(new THREE.CylinderGeometry(0.12, 0.12, 1.5, 8), new THREE.MeshLambertMaterial({ color: 0x78350f }));
  post.position.y = 0.75; bridgeSign.add(post);
  const board = new THREE.Mesh(new THREE.BoxGeometry(1.4, 0.8, 0.15), new THREE.MeshLambertMaterial({ color: 0xf59e0b }));
  board.position.y = 1.45; bridgeSign.add(board);
  bridgeSign.position.set(6.2, 0, -14.8);
  jungleGroup.add(bridgeSign);

  const drumsCircle = new THREE.Group();
  [0xef4444, 0xeab308, 0x3b82f6, 0x22c55e].forEach((c, idx) => {
    const dm = new THREE.Mesh(new THREE.CylinderGeometry(0.45, 0.38, 0.7, 12), new THREE.MeshLambertMaterial({ color: c }));
    const ang = (idx / 4) * Math.PI * 2;
    dm.position.set(Math.cos(ang) * 1.1, 0.35, Math.sin(ang) * 1.1);
    drumsCircle.add(dm);
  });
  drumsCircle.position.set(-2, 0, -24);
  jungleGroup.add(drumsCircle);

  const campfire = new THREE.Group();
  const logs = new THREE.Mesh(new THREE.CylinderGeometry(0.8, 0.9, 0.3, 10), new THREE.MeshLambertMaterial({ color: 0x78350f }));
  logs.position.y = 0.15; campfire.add(logs);
  const flame = new THREE.Mesh(new THREE.ConeGeometry(0.55, 1.2, 8), new THREE.MeshBasicMaterial({ color: 0xf97316 }));
  flame.position.y = 0.8; campfire.add(flame);
  campfire.position.set(-12, 0, -24);
  jungleGroup.add(campfire);

  const cave = new THREE.Mesh(new THREE.SphereGeometry(3.2, 16, 12, 0, Math.PI * 2, 0, Math.PI / 2), new THREE.MeshLambertMaterial({ color: 0x475569 }));
  cave.position.set(8, 0, -29);
  jungleGroup.add(cave);

  const chest = new THREE.Mesh(new THREE.BoxGeometry(1.4, 0.9, 1.0), new THREE.MeshPhongMaterial({ color: 0xfacc15, emissive: 0xb45309, emissiveIntensity: 0.35 }));
  chest.position.set(8, 0.55, -25.5); chest.castShadow = true;
  jungleGroup.add(chest);

  const babyElephant = new THREE.Group();
  const eBody = new THREE.Mesh(new THREE.BoxGeometry(1.2, 0.95, 1.5), new THREE.MeshLambertMaterial({ color: 0x94a3b8 }));
  eBody.position.y = 0.65; babyElephant.add(eBody);
  const eHead = new THREE.Mesh(new THREE.SphereGeometry(0.5, 12, 12), new THREE.MeshLambertMaterial({ color: 0xcbd5e1 }));
  eHead.position.set(0, 1.0, 0.85); babyElephant.add(eHead);
  const eTrunk = new THREE.Mesh(new THREE.CylinderGeometry(0.1, 0.12, 0.7, 8), new THREE.MeshLambertMaterial({ color: 0x94a3b8 }));
  eTrunk.position.set(0, 0.75, 1.35); eTrunk.rotation.x = Math.PI / 3; babyElephant.add(eTrunk);
  babyElephant.position.set(11.5, 0, -26.2);
  babyElephant.visible = false;
  jungleGroup.add(babyElephant);

  // Gems & Butterflies & Fireflies
  const gems = [
    [-6, -2], [6, -3], [-13, -10], [13, -9], [-11, -15],
    [2, -13], [-5, -27], [-16, -22], [14, -22], [4, -28],
  ].map(([x, z], idx) => {
    const gm = new THREE.Mesh(new THREE.OctahedronGeometry(0.35), new THREE.MeshPhongMaterial({ color: 0x22d3ee, emissive: 0x06b6d4, emissiveIntensity: 0.65 }));
    gm.position.set(x, 0.85, z);
    gm.userData = { id: idx, collected: false };
    scene.add(gm);
    return gm;
  });

  const butterflies = [];
  const bfColors = [0xf472b6, 0x38bdf8, 0xfde047, 0xc084fc];
  for (let i = 0; i < 6; i++) {
    const bf = new THREE.Mesh(new THREE.OctahedronGeometry(0.28), new THREE.MeshPhongMaterial({ color: bfColors[i % bfColors.length], emissive: bfColors[i % bfColors.length], emissiveIntensity: 0.7 }));
    bf.position.set(-6 + i * 3.5, 1.35, -3 - (i % 3) * 6);
    bf.userData = { basePos: bf.position.clone(), caught: false, phase: i * 1.4 };
    scene.add(bf); butterflies.push(bf);
  }

  const fireflies = [];
  for (let i = 0; i < 20; i++) {
    const ff = new THREE.Mesh(new THREE.SphereGeometry(0.11, 8, 8), new THREE.MeshBasicMaterial({ color: 0xd9f99d }));
    ff.position.set((Math.random() - 0.5) * 40, 1.0 + Math.random() * 2.5, -4 - Math.random() * 26);
    ff.userData = { base: ff.position.clone(), phase: i * 0.9 };
    ff.visible = false; scene.add(ff); fireflies.push(ff);
  }

  return {
    jungleGroup, waterfallDrops, birds, swayTrees, clouds, bridgePlanks, bridgeBase,
    footprints, mangoTree, deer, monkey, riverSign, bridgeSign,
    drumsCircle, campfire, flame, chest, babyElephant, gems, butterflies, fireflies,
  };
}
