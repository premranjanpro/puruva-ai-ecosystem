// Articulated 3D Cartoon Models: Boy/Girl Explorer, Puruva AI Companion, and NPCs

export function buildCartoonExplorer(THREE, gender = 'boy') {
  const g = new THREE.Group();
  const shirtCol = gender === 'girl' ? 0xec4899 : 0x2563eb;
  const pantsCol = gender === 'girl' ? 0x7c3aed : 0x1e3a8a;
  const skinCol = 0xfde68a;

  const legGeo = new THREE.CylinderGeometry(0.11, 0.10, 0.55, 10);
  const legMat = new THREE.MeshLambertMaterial({ color: pantsCol });
  const leftLeg = new THREE.Mesh(legGeo, legMat);
  leftLeg.position.set(-0.16, 0.30, 0); leftLeg.castShadow = true; g.add(leftLeg);
  const rightLeg = new THREE.Mesh(legGeo, legMat);
  rightLeg.position.set(0.16, 0.30, 0); rightLeg.castShadow = true; g.add(rightLeg);

  const torso = new THREE.Mesh(
    new THREE.CylinderGeometry(0.28, 0.32, 0.68, 12),
    new THREE.MeshLambertMaterial({ color: shirtCol })
  );
  torso.position.y = 0.88; torso.castShadow = true; g.add(torso);
  const pack = new THREE.Mesh(
    new THREE.BoxGeometry(0.36, 0.42, 0.22),
    new THREE.MeshLambertMaterial({ color: 0xf59e0b })
  );
  pack.position.set(0, 0.90, -0.28); g.add(pack);

  const armGeo = new THREE.CylinderGeometry(0.08, 0.08, 0.48, 8);
  const armMat = new THREE.MeshLambertMaterial({ color: skinCol });
  const leftArm = new THREE.Mesh(armGeo, armMat);
  leftArm.position.set(-0.36, 0.86, 0); g.add(leftArm);
  const rightArm = new THREE.Mesh(armGeo, armMat);
  rightArm.position.set(0.36, 0.86, 0); g.add(rightArm);

  const head = new THREE.Mesh(new THREE.SphereGeometry(0.33, 18, 18), new THREE.MeshLambertMaterial({ color: skinCol }));
  head.position.y = 1.50; head.castShadow = true; g.add(head);
  const eyeMat = new THREE.MeshBasicMaterial({ color: 0x0f172a });
  [-0.11, 0.11].forEach((ex) => {
    const eye = new THREE.Mesh(new THREE.SphereGeometry(0.045, 8, 8), eyeMat);
    eye.position.set(ex, 1.53, 0.29); g.add(eye);
  });
  const smile = new THREE.Mesh(
    new THREE.TorusGeometry(0.08, 0.02, 6, 12, Math.PI),
    new THREE.MeshBasicMaterial({ color: 0xbe123c })
  );
  smile.position.set(0, 1.43, 0.29); smile.rotation.z = Math.PI; g.add(smile);

  if (gender === 'girl') {
    const hairBand = new THREE.Mesh(new THREE.TorusGeometry(0.31, 0.05, 8, 16), new THREE.MeshLambertMaterial({ color: 0xf43f5e }));
    hairBand.position.set(0, 1.72, 0); hairBand.rotation.x = Math.PI / 2; g.add(hairBand);
    [-0.32, 0.32].forEach((px) => {
      const puff = new THREE.Mesh(new THREE.SphereGeometry(0.14, 10, 10), new THREE.MeshLambertMaterial({ color: 0x451a03 }));
      puff.position.set(px, 1.58, -0.08); g.add(puff);
    });
  } else {
    const cap = new THREE.Mesh(
      new THREE.SphereGeometry(0.34, 14, 10, 0, Math.PI * 2, 0, Math.PI / 2),
      new THREE.MeshLambertMaterial({ color: 0xef4444 })
    );
    cap.position.y = 1.55; g.add(cap);
    const visor = new THREE.Mesh(new THREE.BoxGeometry(0.38, 0.05, 0.22), new THREE.MeshLambertMaterial({ color: 0xdc2626 }));
    visor.position.set(0, 1.56, 0.28); g.add(visor);
  }

  g.userData = { leftLeg, rightLeg, leftArm, rightArm };
  return g;
}

export function buildPuruvaBuddy(THREE) {
  const puruvaBuddy = new THREE.Group();
  const pDress = new THREE.Mesh(
    new THREE.ConeGeometry(0.32, 0.72, 14),
    new THREE.MeshPhongMaterial({ color: 0x0ea5e9, emissive: 0x0369a1, emissiveIntensity: 0.25 })
  );
  pDress.position.y = 0.45; puruvaBuddy.add(pDress);
  const pHead = new THREE.Mesh(new THREE.SphereGeometry(0.28, 16, 16), new THREE.MeshLambertMaterial({ color: 0xfde68a }));
  pHead.position.y = 1.02; puruvaBuddy.add(pHead);
  const pHair = new THREE.Mesh(
    new THREE.SphereGeometry(0.30, 14, 12, 0, Math.PI * 2, 0, Math.PI * 0.62),
    new THREE.MeshLambertMaterial({ color: 0x451a03 })
  );
  pHair.position.set(0, 1.05, -0.02); pHair.rotation.x = -0.2; puruvaBuddy.add(pHair);
  [-0.09, 0.09].forEach((ex) => {
    const eye = new THREE.Mesh(new THREE.SphereGeometry(0.038, 8, 8), new THREE.MeshBasicMaterial({ color: 0x0f172a }));
    eye.position.set(ex, 1.04, 0.24); puruvaBuddy.add(eye);
  });
  const pArmR = new THREE.Mesh(new THREE.CylinderGeometry(0.055, 0.055, 0.36, 8), new THREE.MeshLambertMaterial({ color: 0xfde68a }));
  pArmR.position.set(0.28, 0.65, 0.05); puruvaBuddy.add(pArmR);
  const pHalo = new THREE.Mesh(new THREE.TorusGeometry(0.34, 0.04, 8, 24), new THREE.MeshBasicMaterial({ color: 0xfde047 }));
  pHalo.rotation.x = Math.PI / 2; pHalo.position.y = 1.38; puruvaBuddy.add(pHalo);
  puruvaBuddy.position.set(1.2, 0.6, 2);
  puruvaBuddy.userData = { rightArm: pArmR, halo: pHalo };
  return puruvaBuddy;
}

export function buildNpc(THREE, bodyCol, headCol, hatCol) {
  const g = new THREE.Group();
  const body = new THREE.Mesh(new THREE.CylinderGeometry(0.36, 0.40, 0.9, 12), new THREE.MeshLambertMaterial({ color: bodyCol }));
  body.position.y = 0.6; body.castShadow = true; g.add(body);
  const head = new THREE.Mesh(new THREE.SphereGeometry(0.34, 16, 16), new THREE.MeshLambertMaterial({ color: headCol }));
  head.position.y = 1.35; head.castShadow = true; g.add(head);
  const hat = new THREE.Mesh(new THREE.ConeGeometry(0.38, 0.35, 12), new THREE.MeshLambertMaterial({ color: hatCol }));
  hat.position.y = 1.72; g.add(hat);
  return g;
}
