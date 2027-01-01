// The widget's 3D weasel. render.py opens this page, asks for each picture and saves it.
import * as THREE from "three";
import { RoomEnvironment } from "three/addons/environments/RoomEnvironment.js";

const WIDE = 540, TALL = 180, INK = "#20174f", PINK = "#ff86b8";
const renderer = new THREE.WebGLRenderer({ alpha: true, antialias: true, preserveDrawingBuffer: true });
renderer.setSize(WIDE * 2, TALL * 2);
renderer.toneMapping = THREE.NeutralToneMapping;
renderer.shadowMap.enabled = true;
document.body.append(renderer.domElement);

const scene = new THREE.Scene();
scene.environment = new THREE.PMREMGenerator(renderer).fromScene(new RoomEnvironment(), 0.04).texture;
scene.environmentIntensity = 0.55;
const sun = new THREE.DirectionalLight("#fff6ee", 2.1);
sun.position.set(-3, 7, 6);
sun.castShadow = true;
sun.shadow.mapSize.set(2048, 2048);
Object.assign(sun.shadow.camera, { left: -8, right: 8, top: 4, bottom: -4 });
sun.shadow.radius = 6;
scene.add(sun);
const rim = new THREE.DirectionalLight("#8f9dff", 1.6);
rim.position.set(4, -2, -3);
scene.add(rim);

// Looking slightly from above and from the front of the weasel.
const camera = new THREE.OrthographicCamera(-6, 6, 2, -2, 0.1, 50);
camera.position.set(2.6, 3.1, 12);
camera.lookAt(0, 0, 0);
camera.updateMatrixWorld();

const clay = (color) => new THREE.MeshPhysicalMaterial({ color, roughness: 0.55, clearcoat: 0.25, clearcoatRoughness: 0.5 });
const fur = clay("#ffffff"), pink = clay(PINK), ink = new THREE.MeshPhysicalMaterial({ color: INK, roughness: 0.25, clearcoat: 1 });
const mesh = (shape, material, x = 0, y = 0, z = 0) => {
  const part = new THREE.Mesh(shape, material);
  part.position.set(x, y, z);
  part.castShadow = part.receiveShadow = true;
  return part;
};
const ball = (r, material, x, y, z, sx = 1, sy = 1, sz = 1) => {
  const part = mesh(new THREE.SphereGeometry(r, 48, 32), material, x, y, z);
  part.scale.set(sx, sy, sz);
  return part;
};
const rod = (points, r, material) => {
  const curve = new THREE.CatmullRomCurve3(points.map((p) => new THREE.Vector3(...p)));
  const group = new THREE.Group();
  group.add(mesh(new THREE.TubeGeometry(curve, 48, r, 20), material));
  for (const end of [0, 1]) { const p = curve.getPoint(end); group.add(ball(r, material, p.x, p.y, p.z)); }
  return group;
};

const bump = (t, from, to) => (t <= from || t >= to ? 0 : Math.sin(((t - from) / (to - from)) * Math.PI));
const wave = (t, from, to, times) => bump(t, from, to) * Math.sin(((t - from) / (to - from)) * Math.PI * 2 * times);

// length: 0 to 1 of the longest body. level: 0 (Good) to 5 (Severe). t: 0 to 1 through the movement.
function build(length, level, t) {
  const sick = level >= 3;
  const all = new THREE.Group();
  const body = 1.15 + length * 5.3, front = body; // body runs from x = 0 to x = body
  const hop = sick ? 0 : bump(t, 0.12, 0.42) * 0.55 + bump(t, 0.42, 0.62) * 0.2;
  const squash = sick ? 0 : bump(t, 0, 0.14) * 0.14 + bump(t, 0.4, 0.5) * 0.1;
  const cough = sick ? Math.max(bump(t, 0.1, 0.3), bump(t, 0.34, 0.54)) : 0;
  const look = sick ? 0 : bump(t, 0.5, 1); // turns to face you
  const wag = wave(t, 0.1, 0.95, sick ? 1 : 3);

  const back = new THREE.CatmullRomCurve3([
    [0, 0, 0], [body * 0.33, 0.1 + cough * 0.28, 0], [body * 0.66, 0.1 + cough * 0.28, 0], [front, 0, 0],
  ].map((p) => new THREE.Vector3(...p)));
  all.add(mesh(new THREE.TubeGeometry(back, 80, 0.62, 40), fur), ball(0.62, fur, 0, 0, 0), ball(0.62, fur, front, 0, 0));

  const legs = [[0.05, 0.3], [0.5, -0.28], [front - 0.5, 0.3], [front - 0.02, -0.28]];
  legs.forEach(([x, z], i) => {
    const swing = sick ? 0 : hop * (i < 2 ? -0.5 : 0.5);
    all.add(rod([[x, -0.35, z], [x + swing * 0.5, -0.7, z], [x + swing, -0.98 + Math.abs(swing) * 0.25, z]], 0.19, fur));
  });

  const sway = wag * 0.55;
  const tail = [[-0.3, 0.05, 0], [-0.9, 0.1 + sway * 0.2, sway * 0.3], [-1.3, 0.5 + sway * 0.35, sway * 0.7], [-1.72, 0.72 + sway * 0.6, sway]];
  all.add(rod(tail, 0.24, fur));
  const end = new THREE.Vector3(...tail[3]), before = new THREE.Vector3(-1.5, 0.62 + sway * 0.5, sway * 0.87);
  all.add(rod([before.toArray(), before.clone().lerp(end, 0.6).toArray(), end.toArray()], 0.255, pink));

  const head = new THREE.Group();
  head.position.set(front + 0.28 + cough * 0.28, 0.4 - cough * 0.12, 0);
  head.rotation.set(0, -0.18 - look * 0.75, -cough * 0.22 + look * 0.08);
  head.add(ball(0.74, fur, 0, 0, 0, 1.08, 0.94, 0.95), ball(0.5, fur, 0.52, -0.14, 0, 1.25, 0.78, 0.84), ball(0.17, pink, 1.14, -0.06, 0));
  for (const z of [0.44, -0.44]) {
    head.add(ball(0.29, fur, -0.22, 0.66, z, 0.62, 1, 1), ball(0.19, pink, -0.09, 0.67, z * 1.04, 0.5, 1, 1));
  }
  const blink = bump(t, 0.68, 0.8);
  for (const side of [1, -1]) {
    if (side < 0 && look < 0.3) continue; // the far eye is hidden from this side
    const eye = new THREE.Group();
    eye.position.set(0.5, 0.2, side > 0 ? 0.52 : -0.4);
    eye.rotation.y = side > 0 ? 0.35 : Math.PI - 0.95;
    const closed = (w, tilt) => { const line = rod([[-w, 0, 0.02], [0, -0.02, 0.06], [w, 0, 0.02]], 0.075, ink); line.rotation.z = tilt; return line; };
    if (level <= 1) {
      if (blink > 0.4) eye.add(closed(0.17, 0));
      else eye.add(ball(0.18, ink, 0, 0, 0), ball(0.055, clay("#ffffff"), side * 0.05, 0.07, 0.15));
    } else if (level === 2) {
      eye.add(ball(0.16, ink, 0, -0.05, 0, 1, look > 0.3 && blink < 0.4 ? 0.9 : 0.5, 1), closed(0.2, 0));
    } else if (level === 3 && cough < 0.3) {
      const brow = closed(0.18, 0.35); brow.position.y = 0.24;
      eye.add(ball(0.15, ink, 0, -0.04, 0), brow);
    } else { // squeezed shut
      const a = closed(0.15, 0.5), b = closed(0.15, -0.5); a.position.y = -0.08; b.position.y = 0.08;
      eye.add(a, b);
    }
    head.add(eye);
  }
  all.add(head);

  if (sick) {
    // Puffs of bad air. At rest three small ones stay, so the picture never looks healthy.
    const fly = t < 0.14 ? 0 : t < 0.9 ? (t - 0.14) / 0.76 : 1;
    const moving = t > 0.14 && t < 0.9;
    [[1.95, 0.34, 0.14], [2.2, 0.0, 0.18], [1.93, -0.34, 0.12]].forEach(([x, y, r], i) => {
      const away = moving ? Math.sin(fly * Math.PI) : 0;
      const grow = 1 + away * (0.7 + i * 0.15);
      all.add(ball(r * grow, clay("#a9a3d6"), front + x - 0.28 + away * 0.34, 0.33 + y * (1 + away * 0.6) + away * 0.14, 0.2));
    });
  }

  all.scale.set(1 + squash * 0.25, 1 - squash, 1);
  all.position.set(0, -squash, 0);
  all.position.y += hop;
  return all;
}

let current;
window.draw = (length, level, t) => {
  if (current) scene.remove(current);
  current = new THREE.Group();
  current.add(build(length, level, t));
  current.scale.setScalar(1.07);
  current.position.set(-3.82, -0.5, 0);
  scene.add(current);
  renderer.render(scene, camera);
  return renderer.domElement.toDataURL("image/png");
};
window.ready = true;
