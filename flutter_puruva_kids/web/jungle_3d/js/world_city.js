// Learning City 3D Environment: Roads, Traffic Light, 6 Educational Stations

export function buildLearningCity(THREE, scene) {
  const cityGroup = new THREE.Group();
  const roadMat = new THREE.MeshLambertMaterial({ color: 0x334155 });

  const mainRoad = new THREE.Mesh(new THREE.BoxGeometry(4.5, 0.09, 34), roadMat);
  mainRoad.position.set(0, 0.04, -13); cityGroup.add(mainRoad);
  [-5, -14, -23].forEach((rz) => {
    const cr = new THREE.Mesh(new THREE.BoxGeometry(26, 0.09, 3.8), roadMat);
    cr.position.set(0, 0.04, rz); cityGroup.add(cr);
  });

  const tPole = new THREE.Mesh(new THREE.CylinderGeometry(0.1, 0.1, 2.4, 8), new THREE.MeshLambertMaterial({ color: 0x1e293b }));
  tPole.position.set(2.8, 1.2, -3); cityGroup.add(tPole);
  [0xef4444, 0xfacc15, 0x22c55e].forEach((c, idx) => {
    const bulb = new THREE.Mesh(new THREE.SphereGeometry(0.16, 8, 8), new THREE.MeshBasicMaterial({ color: c }));
    bulb.position.set(2.8, 2.3 - idx * 0.35, -2.85); cityGroup.add(bulb);
  });

  function buildStation(x, z, wallCol, roofCol) {
    const b = new THREE.Group();
    const base = new THREE.Mesh(new THREE.BoxGeometry(3.4, 2.6, 3.0), new THREE.MeshLambertMaterial({ color: wallCol }));
    base.position.y = 1.3; base.castShadow = true; b.add(base);
    const roof = new THREE.Mesh(new THREE.ConeGeometry(2.6, 1.4, 4), new THREE.MeshLambertMaterial({ color: roofCol }));
    roof.position.y = 3.3; roof.rotation.y = Math.PI / 4; b.add(roof);
    const door = new THREE.Mesh(new THREE.BoxGeometry(0.9, 1.4, 0.12), new THREE.MeshLambertMaterial({ color: 0xfef08a }));
    door.position.set(0, 0.7, 1.52); b.add(door);
    b.position.set(x, 0, z);
    cityGroup.add(b);
    return b;
  }

  const cityStations = {
    1: buildStation(-8, -5, 0x3b82f6, 0x1d4ed8),
    2: buildStation(8, -5, 0x22c55e, 0x15803d),
    3: buildStation(-10, -14, 0xf59e0b, 0xb45309),
    4: buildStation(10, -14, 0xec4899, 0xbe185d),
    5: buildStation(-8, -23, 0x8b5cf6, 0x6d28d9),
    6: buildStation(8, -23, 0xef4444, 0xb91c1c),
  };

  cityGroup.visible = false;
  scene.add(cityGroup);
  return { cityGroup, cityStations };
}
