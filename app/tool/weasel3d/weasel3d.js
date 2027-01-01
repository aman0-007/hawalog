// The widget's 3D weasel. render.py opens this page, asks for each picture and saves it.
//
// The body is not made of cylinders. It is a "distance field": a formula that says how far any point is from the
// weasel. Soft joins between its parts make one smooth skin, and "surface nets" turn the formula into triangles.
import * as THREE from "three";
import { RoomEnvironment } from "three/addons/environments/RoomEnvironment.js";

const INK = "#20174f", PINK = "#ff86b8";
const renderer = new THREE.WebGLRenderer({ alpha: true, antialias: true, preserveDrawingBuffer: true });
renderer.toneMapping = THREE.NeutralToneMapping;
renderer.shadowMap.enabled = true;
document.body.append(renderer.domElement);

const scene = new THREE.Scene();
scene.environment = new THREE.PMREMGenerator(renderer).fromScene(new RoomEnvironment(), 0.04).texture;
scene.environmentIntensity = 0.6;
const sun = new THREE.DirectionalLight("#fff4ec", 2);
sun.position.set(-3, 8, 7);
sun.castShadow = true;
sun.shadow.mapSize.set(2048, 2048);
Object.assign(sun.shadow.camera, { left: -11, right: 11, top: 9, bottom: -9, far: 60 });
sun.shadow.radius = 5;
sun.shadow.normalBias = 0.06;
scene.add(sun);
const rim = new THREE.DirectionalLight("#9aa6ff", 1.5);
rim.position.set(4, -2, -3);
scene.add(rim);

// Looking slightly down, so the run around the circle can be seen.
const camera = new THREE.OrthographicCamera(-6, 6, 2, -2, 0.1, 60);
camera.position.set(1.2, 3.9, 12);
camera.lookAt(0, 0, 0);
camera.updateMatrixWorld();

// ---- Small maths helpers ----
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const mix = (a, b, t) => a + (b - a) * t;
const smooth = (t) => { t = clamp(t); return t * t * (3 - 2 * t); };
const bump = (t, from, to) => (t <= from || t >= to ? 0 : Math.sin(((t - from) / (to - from)) * Math.PI));
const V = (x, y, z) => new THREE.Vector3(x, y, z);

// ---- Distance field ----
const join = (a, b, k) => { const h = Math.max(k - Math.abs(a - b), 0) / k; return Math.min(a, b) - h * h * k * 0.25; };
function cone(x, y, z, c) { // a rod whose ends can have different sizes
  const px = x - c.ax, py = y - c.ay, pz = z - c.az;
  const h = clamp((px * c.bx + py * c.by + pz * c.bz) / c.len2);
  return Math.hypot(px - c.bx * h, py - c.by * h, pz - c.bz * h) - mix(c.ra, c.rb, h);
}
const makeCone = (a, b, ra, rb) => ({
  ax: a.x, ay: a.y, az: a.z, bx: b.x - a.x, by: b.y - a.y, bz: b.z - a.z, ra, rb, len2: Math.max(a.distanceToSquared(b), 1e-6),
});
function egg(x, y, z, cx, cy, cz, rx, ry, rz) {
  x -= cx; y -= cy; z -= cz;
  const a = Math.hypot(x / rx, y / ry, z / rz);
  return a < 1e-4 ? -Math.min(rx, ry, rz) : (a * (a - 1)) / Math.hypot(x / (rx * rx), y / (ry * ry), z / (rz * rz));
}
function headField(x, y, z) { // the head looks along +x
  z = Math.abs(z);
  let d = egg(x, y, z, 0, 0.05, 0, 0.95, 0.86, 0.95);
  d = join(d, egg(x, y, z, 0.26, -0.26, 0.4, 0.56, 0.48, 0.5), 0.35); // round cheeks
  d = join(d, egg(x, y, z, 0.84, -0.24, 0, 0.36, 0.27, 0.34), 0.3); // short muzzle
  return join(d, egg(x, y, z, -0.08, 0.82, 0.6, 0.25, 0.34, 0.34), 0.14); // ears
}

// ---- The track ----
// One round of the whole widget: along the bottom, up the right side, back along the top, and down the left side.
// x goes right and v goes up the widget. The top is far away, so the weasel is smaller there and behind the text.
const SIDE = 1.15, FAR = 0.62;
let view; // { straight, rise, lap, arc }: set for every picture
const ARC = 64;
function setTrack(straight, rise) {
  const half = rise / 2, arc = [0];
  for (let i = 1; i <= ARC; i++) { // walk along half an ellipse and note the distance
    const a = ((i - 0.5) / ARC) * Math.PI;
    arc.push(arc[i - 1] + Math.hypot(SIDE * Math.cos(a), half * Math.sin(a)) * (Math.PI / ARC));
  }
  view = { straight, rise, half, arc, bend: arc[ARC], lap: 2 * straight + 2 * arc[ARC] };
}
function bendAt(s) { // distance along the half ellipse -> its angle
  let i = 1;
  while (i < ARC && view.arc[i] < s) i++;
  return ((i - 1 + (s - view.arc[i - 1]) / (view.arc[i] - view.arc[i - 1])) / ARC) * Math.PI;
}
function track(s) {
  const { straight, rise, half, bend, lap } = view;
  s = ((s % lap) + lap) % lap;
  let x, v, angle;
  if (s <= straight) [x, v, angle] = [s, 0, 0];
  else if (s <= straight + bend) {
    const a = bendAt(s - straight);
    [x, v, angle] = [straight + SIDE * Math.sin(a), half - half * Math.cos(a), Math.atan2(half * Math.sin(a), SIDE * Math.cos(a))];
  } else if (s <= 2 * straight + bend) [x, v, angle] = [2 * straight + bend - s, rise, Math.PI];
  else {
    const a = bendAt(s - 2 * straight - bend);
    [x, v, angle] = [-SIDE * Math.sin(a), half + half * Math.cos(a), Math.PI + Math.atan2(half * Math.sin(a), SIDE * Math.cos(a))];
  }
  return { x, y: v * 0.95, z: -v * 0.3, angle, size: mix(1, FAR, v / rise) };
}

// ---- Turning the field into a mesh (naive surface nets) ----
function skin(field, box, step) {
  const nx = Math.ceil((box.max.x - box.min.x) / step) + 1, ny = Math.ceil((box.max.y - box.min.y) / step) + 1;
  const nz = Math.ceil((box.max.z - box.min.z) / step) + 1;
  const d = new Float32Array(nx * ny * nz), at = (i, j, k) => i + nx * (j + ny * k);
  for (let k = 0; k < nz; k++) for (let j = 0; j < ny; j++) for (let i = 0; i < nx;) {
    const v = field(box.min.x + i * step, box.min.y + j * step, box.min.z + k * step);
    d[at(i, j, k)] = v;
    // Far away from the skin, the next few points cannot touch it either.
    let jump = Math.max(1, Math.floor((Math.abs(v) * 0.7) / step));
    while (--jump > 0 && i + 1 < nx) d[at(++i, j, k)] = v;
    i++;
  }
  const index = new Int32Array(nx * ny * nz).fill(-1), spots = [], faces = [];
  for (let k = 0; k < nz - 1; k++) for (let j = 0; j < ny - 1; j++) for (let i = 0; i < nx - 1; i++) {
    let sx = 0, sy = 0, sz = 0, n = 0;
    const corner = (c) => d[at(i + (c & 1), j + ((c >> 1) & 1), k + (c >> 2))];
    for (let c = 0; c < 8; c++) for (const bit of [1, 2, 4]) {
      if (c & bit) continue;
      const a = corner(c), b = corner(c | bit);
      if (a < 0 === b < 0) continue;
      const t = a / (a - b);
      sx += (c & 1) + (bit === 1 ? t : 0); sy += ((c >> 1) & 1) + (bit === 2 ? t : 0); sz += (c >> 2) + (bit === 4 ? t : 0); n++;
    }
    if (!n) continue;
    index[at(i, j, k)] = spots.length / 3;
    spots.push(box.min.x + (i + sx / n) * step, box.min.y + (j + sy / n) * step, box.min.z + (k + sz / n) * step);
  }
  const quad = (a, b, c, e, flip) => (flip ? faces.push(a, c, b, a, e, c) : faces.push(a, b, c, a, c, e));
  for (let k = 1; k < nz - 1; k++) for (let j = 1; j < ny - 1; j++) for (let i = 1; i < nx - 1; i++) {
    const here = d[at(i, j, k)] < 0;
    if (here !== d[at(i + 1, j, k)] < 0) quad(index[at(i, j - 1, k - 1)], index[at(i, j, k - 1)], index[at(i, j, k)], index[at(i, j - 1, k)], !here);
    if (here !== d[at(i, j + 1, k)] < 0) quad(index[at(i - 1, j, k - 1)], index[at(i - 1, j, k)], index[at(i, j, k)], index[at(i, j, k - 1)], !here);
    if (here !== d[at(i, j, k + 1)] < 0) quad(index[at(i - 1, j - 1, k)], index[at(i, j - 1, k)], index[at(i, j, k)], index[at(i - 1, j, k)], !here);
  }
  const shape = new THREE.BufferGeometry();
  const normals = new Float32Array(spots.length), e = 0.01;
  for (let v = 0; v < spots.length; v += 3) {
    const [x, y, z] = [spots[v], spots[v + 1], spots[v + 2]];
    const gx = field(x + e, y, z) - field(x - e, y, z), gy = field(x, y + e, z) - field(x, y - e, z), gz = field(x, y, z + e) - field(x, y, z - e);
    const l = Math.hypot(gx, gy, gz) || 1;
    normals.set([gx / l, gy / l, gz / l], v);
  }
  shape.setAttribute("position", new THREE.BufferAttribute(new Float32Array(spots), 3));
  shape.setAttribute("normal", new THREE.BufferAttribute(normals, 3));
  shape.setIndex(faces);
  return shape;
}

// ---- Materials and small solid parts ----
const furry = new THREE.MeshPhysicalMaterial({ vertexColors: true, roughness: 0.62, sheen: 0.6, sheenRoughness: 0.5, sheenColor: "#ffe9f4" });
const gloss = (color, more = {}) => new THREE.MeshPhysicalMaterial({ color, roughness: 0.18, clearcoat: 1, clearcoatRoughness: 0.1, ...more });
const ink = gloss(INK), pink = gloss(PINK, { roughness: 0.4 }), soft = new THREE.MeshPhysicalMaterial({ color: "#ff9dc4", roughness: 0.7 });
const white = new THREE.MeshBasicMaterial({ color: "#ffffff" }), fog = gloss("#a9a3d6", { roughness: 0.5 }), lid = new THREE.MeshPhysicalMaterial({ color: "#f7eff6", roughness: 0.62 });
const ball = (r, material, p, sx = 1, sy = 1, sz = 1) => {
  const part = new THREE.Mesh(new THREE.SphereGeometry(r, 36, 24), material);
  part.position.copy(p); part.scale.set(sx, sy, sz); part.castShadow = false; part.receiveShadow = material !== white;
  return part;
};
const line = (points, r, material = ink) => {
  const curve = new THREE.CatmullRomCurve3(points), group = new THREE.Group();
  group.add(new THREE.Mesh(new THREE.TubeGeometry(curve, 24, r, 12), material), ball(r, material, points[0]), ball(r, material, points.at(-1)));
  return group;
};
/** The point on the head's skin in this direction, so that the face always sits exactly on it. */
function onHead(x, y, z, lift = 0) {
  const way = V(x, y, z).normalize();
  let far = 2.4;
  for (let i = 0; i < 60; i++) far -= headField(way.x * far, way.y * far, way.z * far) * 0.8;
  return way.multiplyScalar(far + lift);
}

function face(level, { blink, cough, look }) {
  const group = new THREE.Group();
  group.add(ball(0.125, pink, onHead(1, -0.13, 0, -0.03), 0.85, 0.8, 1.15));
  for (const side of [1, -1]) {
    group.add(ball(0.24, soft, V(0.07, 0.86, side * 0.61), 0.5, 1, 1)); // inside of the ear
    const eye = new THREE.Group(), spot = onHead(0.86, 0.17, side * 0.52, -0.03);
    eye.position.copy(spot);
    eye.lookAt(spot.clone().multiplyScalar(2)); // +z of the eye now points away from the head
    const shut = (bend) => line([V(-0.17, 0, 0.03), V(0, bend, 0.09), V(0.17, 0, 0.03)], 0.042);
    if (level >= 4 || cough > 0.35) { // squeezed shut: > <
      eye.add(line([V(-0.13 * side, 0.12, 0.04), V(0.12 * side, 0, 0.08), V(-0.13 * side, -0.12, 0.04)].map((p) => p.setX(-p.x)), 0.045));
    } else if (blink > 0.45) {
      eye.add(shut(0.1));
    } else {
      eye.add(ball(0.2, ink, V(0, 0, 0), 0.95, 1.12, 0.55));
      eye.add(ball(0.066, white, V(-0.06, 0.1, 0.1)), ball(0.033, white, V(0.06, -0.08, 0.115)));
      if (level === 2 && look < 0.35) { // sleepy: the lid covers the upper half
        const cover = new THREE.Mesh(new THREE.SphereGeometry(0.235, 36, 24, 0, Math.PI * 2, 0, Math.PI / 2), lid);
        cover.scale.set(0.98, 1.06, 0.62); cover.rotation.x = 0.12; cover.position.y = 0.02;
        eye.add(cover, line([V(-0.21, 0.02, 0.05), V(0, -0.005, 0.15), V(0.21, 0.02, 0.05)], 0.028));
      }
    }
    group.add(eye);
    if (level === 3 && cough < 0.35) { // worried eyebrows
      group.add(line([onHead(0.8, 0.6, side * 0.27, 0.02), onHead(0.72, 0.56, side * 0.47, 0.02), onHead(0.6, 0.45, side * 0.68, 0.02)], 0.04));
    }
  }
  const lip = (y, z) => onHead(1, y, z, 0.0);
  if (level <= 1) group.add(line([lip(-0.3, -0.2), lip(-0.39, -0.1), lip(-0.31, 0), lip(-0.39, 0.1), lip(-0.3, 0.2)], 0.026)); // a little smile
  else if (level === 2) group.add(line([lip(-0.37, -0.1), lip(-0.38, 0), lip(-0.37, 0.1)], 0.026));
  else if (cough > 0.35) group.add(ball(0.12, ink, lip(-0.4, 0).multiplyScalar(0.98), 0.6, 1.1, 1));
  else group.add(line([lip(-0.42, -0.14), lip(-0.35, -0.05), lip(-0.41, 0.03), lip(-0.35, 0.13)], 0.026)); // a wobbly mouth
  return group;
}

// length: 0 to 1 of the longest body. level: 0 (Good) to 5 (Severe). t: 0 to 1 through the scene.
// wide and tall: the size of the picture, where the weasel's head is about 2 units.
function build(length, level, t, wide, tall) {
  const sick = level >= 3, straight = 1.55 + length * 5.5;
  setTrack(Math.max(straight, wide - 4.3), tall - 3.5);
  const { lap } = view;
  // The scene: crouch, run one round, land, then look at you (or cough when the air is poor).
  const run = clamp((t - 0.05) / 0.72), ran = mix(run, smooth(run), 0.6), going = clamp(bump(t, 0.03, 0.8) * 3);
  const crouch = bump(t, 0, 0.08) + bump(t, 0.76, 0.84) * 0.8;
  const look = bump(t, 0.8, 1), blink = bump(t, 0.87, 0.95);
  const cough = sick ? Math.max(bump(t, 0.8, 0.89), bump(t, 0.9, 0.98)) : 0;
  const stride = ran * 6 * Math.PI * 2;
  const bounce = going * Math.abs(Math.sin(stride / 2)) * (sick ? 0.1 : 0.24);
  const gallop = going * Math.sin(stride) * (sick ? 0.08 : 0.2);
  const middle = track(ran * lap + straight / 2).size;

  const place = (u, up = 0) => { // u: 0 at the hips, 1 at the chest
    const p = track(ran * lap + straight / 2 + (u - 0.5) * straight * middle);
    return { ...p, point: V(p.x, p.y + (up + bounce - crouch * 0.13) * p.size, p.z), ahead: V(Math.cos(p.angle), 0, -Math.sin(p.angle)) };
  };
  const side = (ahead) => V(-ahead.z, 0, ahead.x);

  // Spine: chubby hips, a slimmer waist and a soft chest. The back is gently arched.
  const count = Math.max(4, Math.round(straight / 0.42)), spine = [], rods = [];
  for (let i = 0; i <= count; i++) {
    const u = i / count, hips = Math.exp(-(((u * straight - 0.12) / (0.62 + length * 0.35)) ** 2)), chest = Math.exp(-((((1 - u) * straight - 0.05) / (0.6 + length * 0.3)) ** 2));
    const arch = Math.sin(u * Math.PI) * (0.1 + gallop + cough * 0.3) + Math.sin(u * Math.PI * 2) * (0.05 + length * 0.1) * (1 - going * 0.6);
    const at = place(u, arch);
    spine.push({ p: at.point, r: (0.53 - length * 0.03 + 0.29 * hips + 0.13 * chest) * (1 + crouch * 0.05) * at.size });
  }
  for (let i = 0; i < count; i++) rods.push(makeCone(spine[i].p, spine[i + 1].p, spine[i].r, spine[i + 1].r));

  const chest = place(1), hips = place(0), k = chest.size;
  const head = new THREE.Object3D();
  head.position.copy(chest.point).addScaledVector(chest.ahead, (0.42 + cough * 0.22) * k).add(V(0, (0.66 + gallop * -0.35 - cough * 0.22) * k, 0));
  // At rest the face is turned towards you. While running it looks where it goes.
  head.rotation.set(0, chest.angle - (0.68 + look * (sick ? 0.1 : 0.42)) * (1 - going), (sick ? -0.06 : 0) - cough * 0.3, "YXZ");
  head.rotateX(look * (sick ? 0 : 0.16));
  head.scale.setScalar(k);
  head.updateMatrixWorld();
  rods.push(makeCone(chest.point, head.position, 0.62 * k, 0.55 * k));
  const inverse = head.matrixWorld.clone().invert().elements;

  const legs = [], paws = [];
  [[0.1, 1, 0], [0.34, -1, 0.5], [straight - 0.42, 1, Math.PI], [straight - 0.12, -1, Math.PI + 0.5]].forEach(([s, lr, phase]) => {
    const spot = place(s / straight), q = spot.size, out = side(spot.ahead).multiplyScalar(lr * 0.36 * q);
    const swing = going * Math.sin(stride + phase) * 0.46, lift = going * Math.max(0, Math.cos(stride + phase)) * 0.2;
    const hip = spot.point.clone().add(out).add(V(0, -0.34 * q, 0));
    const paw = V(spot.point.x, spot.y + (-1.02 + lift) * q, spot.point.z).add(out).addScaledVector(spot.ahead, swing * q);
    legs.push(makeCone(hip, paw, 0.3 * q, 0.215 * q));
    const toe = paw.clone().addScaledVector(spot.ahead, 0.13 * q).add(V(0, -0.02 * q, 0));
    legs.push(makeCone(paw, toe, 0.215 * q, 0.185 * q));
    paws.push(toe);
  });

  // A fluffy tail: thin where it starts, thick in the middle, with a soft pink end.
  const wag = Math.sin(t * Math.PI * 2 * 3) * (going * 0.35 + look * (sick ? 0.1 : 0.5));
  const h = hips.size, back = hips.ahead.clone().negate(), across = side(hips.ahead), from = hips.point, tail = [];
  [[0.5, 0.12, 0.28, 0], [0.9, 0.16, 0.33, 0.25], [1.2, 0.4, 0.41, 0.6], [1.34, 0.78, 0.42, 0.9], [1.28, 1.14, 0.27, 1.15]].forEach(([b, up, r, sway]) => {
    tail.push({ p: from.clone().addScaledVector(back, (b + going * up * 0.25) * h).add(V(0, up * (1 - going * 0.35) * h, 0)).addScaledVector(across, wag * sway * h), r: r * h });
  });
  const tails = tail.slice(1).map((bit, i) => makeCone(tail[i].p, bit.p, tail[i].r, bit.r));

  const reach = new THREE.Box3();
  for (const { p, r } of [...spine, ...tail]) reach.expandByPoint(p.clone().addScalar(r)).expandByPoint(p.clone().addScalar(-r));
  for (const p of paws) reach.expandByPoint(p.clone().addScalar(0.3)).expandByPoint(p.clone().addScalar(-0.3));
  reach.expandByPoint(head.position.clone().addScalar(1.35)).expandByPoint(head.position.clone().addScalar(-1.35));
  reach.expandByScalar(0.15);

  const m = inverse;
  const inHead = (x, y, z) => [m[0] * x + m[4] * y + m[8] * z + m[12], m[1] * x + m[5] * y + m[9] * z + m[13], m[2] * x + m[6] * y + m[10] * z + m[14]];
  const field = (x, y, z) => {
    let d = 1e3;
    for (const rod of rods) d = join(d, cone(x, y, z, rod), 0.22);
    let limbs = 1e3;
    for (const leg of legs) limbs = Math.min(limbs, cone(x, y, z, leg));
    d = join(d, limbs, 0.26);
    let fluff = 1e3;
    for (const bit of tails) fluff = join(fluff, cone(x, y, z, bit), 0.12);
    d = join(d, fluff, 0.3);
    return join(d, headField(...inHead(x, y, z)) * k, 0.3);
  };
  const shape = skin(field, reach, mix(0.045, 0.062, (k - FAR) / (1 - FAR)));

  // Colours are painted on the skin: blush on the cheeks, pink toes and tail tip.
  const spots = shape.getAttribute("position"), colors = new Float32Array(spots.count * 3);
  const base = new THREE.Color("#fffdfb"), blush = new THREE.Color("#ff9cc2"), tip = new THREE.Color(PINK), mixed = new THREE.Color();
  const h0 = hips.size;
  for (let i = 0; i < spots.count; i++) {
    const [x, y, z] = [spots.getX(i), spots.getY(i), spots.getZ(i)];
    mixed.copy(base);
    const h = inHead(x, y, z);
    mixed.lerp(blush, 0.75 * smooth(1 - Math.hypot(h[0] - 0.62, h[1] + 0.2, Math.abs(h[2]) - 0.68) / 0.34));
    for (const p of paws) mixed.lerp(blush, 0.6 * smooth(1 - Math.hypot(x - p.x, (y - p.y) * 1.2, z - p.z) / (0.3 * k)));
    mixed.lerp(tip, smooth((0.66 * h0 - Math.hypot(x - tail[4].p.x, y - tail[4].p.y, z - tail[4].p.z)) / 0.12));
    mixed.toArray(colors, i * 3);
  }
  shape.setAttribute("color", new THREE.BufferAttribute(colors, 3));
  const all = new THREE.Group(), body = new THREE.Mesh(shape, furry);
  body.castShadow = body.receiveShadow = true;
  const mask = face(level, { blink, cough, look: sick ? 0 : look });
  mask.applyMatrix4(head.matrixWorld);
  all.add(body, mask);

  if (sick && going < 0.05) { // puffs of bad air, blown away by each cough
    const blown = bump(t, 0.8, 1), mouth = V(1.42, -0.2, 0).applyMatrix4(head.matrixWorld), way = V(1, 0, 0).transformDirection(head.matrixWorld);
    [[0.34, 0.3, 0.12], [0.6, 0.02, 0.16], [0.32, -0.26, 0.1]].forEach(([f, up, r], i) => {
      all.add(ball(r * (1 + blown * (0.7 + i * 0.2)), fog, mouth.clone().addScaledVector(way, f + blown * 0.3).add(V(0, up * (1 + blown * 0.6) + blown * 0.12, 0))));
    });
  }
  return all;
}

let current;
const PIXELS = 42; // for one unit
window.draw = (length, level, t, wide, tall) => {
  if (current) { scene.remove(current); current.traverse((part) => part.geometry?.dispose()); }
  current = new THREE.Group();
  current.add(build(length, level, t, wide, tall));
  scene.add(current);
  renderer.setSize(Math.round(wide * PIXELS) * 2, Math.round(tall * PIXELS) * 2);
  // The tail tip at rest sits at the left edge and the front paws on the bottom edge.
  const corner = V(-2.02, -1.5, 0.3).applyMatrix4(camera.matrixWorldInverse);
  Object.assign(camera, { left: corner.x, right: corner.x + wide, bottom: corner.y, top: corner.y + tall });
  camera.updateProjectionMatrix();
  sun.target.position.set(wide / 2 - 2, tall / 2 - 1.5, 0); sun.target.updateMatrixWorld();
  sun.position.copy(sun.target.position).add(V(-3, 8, 7));
  renderer.render(scene, camera);
  return renderer.domElement.toDataURL("image/png");
};
window.ready = true;
