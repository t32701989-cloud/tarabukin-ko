// Small 3D renderer for the previews: Parts, WedgeParts and cylinders with the light of a ViewportFrame.
// const v = await open(browser, nodeModules); await v.shot({ parts, cam, w, h, light... }) -> png buffer
const fs = require('fs'), path = require('path');
module.exports.open = async (browser, modules) => {
  const page = await browser.newPage({ viewport: { width: 64, height: 64 } });
  page.on('pageerror', e => console.log('view3d', e.message));
  await page.route('http://view/**', r => {
    const f = new URL(r.request().url()).pathname;
    if (f === '/') return r.fulfill({ contentType: 'text/html', body: '<script type="module">import * as T from "/three.module.js"; window.T = T; window.ok = 1</script>' });
    return r.fulfill({ contentType: 'text/javascript', body: fs.readFileSync(path.join(modules, 'three/build', f)) });
  });
  await page.goto('http://view/');
  await page.waitForFunction('window.ok');
  await page.evaluate(() => {
    const r = window.r = new T.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true });
    r.outputColorSpace = T.LinearSRGBColorSpace; T.ColorManagement.enabled = false;
    const quad = (a, b, c, d) => [a, b, c, a, c, d];
    const X = .5, box = [], wedge = [];
    const V = (x, y, z) => [x * X, y * X, z * X];
    [[[1,-1,1],[1,-1,-1],[1,1,-1],[1,1,1]],[[-1,-1,-1],[-1,-1,1],[-1,1,1],[-1,1,-1]],[[-1,1,1],[1,1,1],[1,1,-1],[-1,1,-1]],[[-1,-1,-1],[1,-1,-1],[1,-1,1],[-1,-1,1]],[[-1,-1,1],[1,-1,1],[1,1,1],[-1,1,1]],[[1,-1,-1],[-1,-1,-1],[-1,1,-1],[1,1,-1]]].forEach(q => box.push(...quad(...q.map(p => V(...p)))));
    // wedge: bottom, back (+Z), slope from the front bottom edge to the back top edge, two triangles
    [[[-1,-1,-1],[1,-1,-1],[1,-1,1],[-1,-1,1]],[[-1,-1,1],[1,-1,1],[1,1,1],[-1,1,1]],[[1,-1,-1],[-1,-1,-1],[-1,1,1],[1,1,1]]].forEach(q => wedge.push(...quad(...q.map(p => V(...p)))));
    wedge.push(V(1,-1,-1), V(1,1,1), V(1,-1,1), V(-1,-1,-1), V(-1,-1,1), V(-1,1,1));
    const cyl = [], N = 24;
    for (let i = 0; i < N; i++) {
      const a = i / N * 2 * Math.PI, b = (i + 1) / N * 2 * Math.PI, p = (x, t) => V(x, Math.cos(t), Math.sin(t));
      cyl.push(...quad(p(-1, a), p(1, a), p(1, b), p(-1, b)), V(1, 0, 0), p(1, a), p(1, b), V(-1, 0, 0), p(-1, b), p(-1, a));
    }
    const SHAPE = { Block: box, Wedge: wedge, Cylinder: cyl };
    window.draw = o => {
      r.setPixelRatio(1); r.setSize(o.w, o.h);
      r.setClearColor(o.bg || 0, o.bg ? 1 : 0);
      const pos = [], col = [], L = new T.Vector3(...o.dir).normalize().negate();
      const m = new T.Matrix4(), a = new T.Vector3(), b = new T.Vector3(), c = new T.Vector3(), n = new T.Vector3();
      for (const p of o.parts) {
        const R = p.rot, g = SHAPE[p.shape];
        const t = v => new T.Vector3(v[0] * p.size[0], v[1] * p.size[1], v[2] * p.size[2]);
        const w = v => { const q = t(v); return new T.Vector3(...[0, 1, 2].map(i => R[i][0] * q.x + R[i][1] * q.y + R[i][2] * q.z + p.pos[i])); };
        for (let i = 0; i < g.length; i += 3) {
          const P = [w(g[i]), w(g[i + 1]), w(g[i + 2])];
          n.crossVectors(b.subVectors(P[1], P[0]), c.subVectors(P[2], P[0])).normalize();
          const k = Math.max(0, n.dot(L));
          P.forEach(q => { pos.push(q.x, q.y, q.z); for (let j = 0; j < 3; j++) col.push(Math.min(1, p.color[j] / 255 * (o.ambient[j] + o.light[j] * k) / 255)); });
        }
      }
      const geo = new T.BufferGeometry();
      geo.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); geo.setAttribute('color', new T.Float32BufferAttribute(col, 3));
      const mesh = new T.Mesh(geo, new T.MeshBasicMaterial({ vertexColors: true, side: T.DoubleSide }));
      const scene = new T.Scene(); scene.add(mesh);
      const cam = new T.PerspectiveCamera(o.cam.fov, o.w / o.h, 0.1, 500), K = o.cam.rot, q = o.cam.pos;
      cam.matrixAutoUpdate = false;
      cam.matrix.set(K[0][0], K[0][1], K[0][2], q[0], K[1][0], K[1][1], K[1][2], q[1], K[2][0], K[2][1], K[2][2], q[2], 0, 0, 0, 1);
      cam.matrixWorldNeedsUpdate = true; scene.add(cam);
      r.render(scene, cam); geo.dispose();
      return r.domElement.toDataURL();
    };
  });
  return { shot: async o => Buffer.from((await page.evaluate(o => draw(o), o)).split(',')[1], 'base64'), close: () => page.close() };
};
// camera looking from `from` to `at` (rows of a rotation matrix, like CFrame.lookAt), rolled by `roll` degrees
module.exports.look = (from, at, fov, roll = 0) => {
  const s = (a, b) => a.map((v, i) => v - b[i]), u = a => { const l = Math.hypot(...a); return a.map(v => v / l) }, x = (a, b) => [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]];
  const z = u(s(from, at)); let r = u(x([0, 1, 0], z)), y = x(z, r);
  const c = Math.cos(roll * Math.PI / 180), n = Math.sin(roll * Math.PI / 180);
  const r2 = r.map((v, i) => v * c + y[i] * n), y2 = y.map((v, i) => v * c - r[i] * n);
  return { pos: from, rot: [0, 1, 2].map(i => [r2[i], y2[i], z[i]]), fov };
};
