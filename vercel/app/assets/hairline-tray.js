/* Hairline tray figure (source: design/hairline/tray.js), scoped so its names don't clash with the dashboard's. */
(() => {
/**
 * Tray: fifteen phones lying in a 3 × 5 tray, the object MultiScan reads. The
 * pointer is projected onto the tray's floor, and each phone lifts out of its
 * pocket by its distance to it, on its own spring; the one nearest takes the
 * bright edge and the read-out names its slot, R1C1 to R3C5. At rest a gentle
 * swell lifts R2C2 highest. The slider is the reach, in slots.
 *
 * The pattern: a continuous field (Terrain), with discrete parts. Ground-plane
 * hit test, springs, falloff with a floor, paint back to front by x + y.
 */
const {
  Cam, clamp, facing, fit, prism, proj, rings, rrect, ringAt, poly, unproj, spring, stepS,
  flatDot, mk, place, pointer, put, register, disposer, solid,
} = HL;

const COLS = 5, ROWS = 3, PX = 22, PY = 36, PW = 16, PL = 31, TH = 4, LMAX = 34, M = 7, PB = 6;
const EX = COLS * PX, EY = ROWS * PY;

/** Share of full lift at u reaches from the pointer: 1 → .3 at 45% → .06 at the edge and beyond. */
const falloff = (u) => (u <= 0 ? 1 : u <= 0.45 ? 1 - (u / 0.45) * 0.7 : u <= 1 ? 0.3 - ((u - 0.45) / 0.55) * 0.24 : 0.06);

function mount({ stage, svg, read }, value) {
  const bag = disposer();
  const C = Cam(45, 0.5, 2.0);
  fit(C, [[-M, -M, -PB], [EX + M, EY + M, -PB], [EX + M, -M, -PB], [-M, EY + M, -PB], [0, 0, LMAX + TH], [EX, 0, LMAX + TH]], 200, 166);
  const P = proj(C), front = facing(C);
  let R = value * PX, over = null;

  const g = mk("g", {}, svg);
  // the tray: a low rounded plinth
  const [tr, ti] = rings(-M, -M, EX + M, EY + M, 10, 2.2);
  put(solid(g), prism(P, front, tr, ti, -PB, 0));

  // pockets lie on the floor, under every phone; a lifted phone uncovers its own
  const floor = mk("g", {}, g);
  // phones: appended back to front, and re-sorted by depth as they lift (a raised phone comes towards the eye)
  const cells = [];
  for (let s = 0; s <= COLS + ROWS - 2; s++) for (let i = 0; i < COLS; i++) {
    const j = s - i;
    if (j < 0 || j >= ROWS) continue;
    const x0 = i * PX + (PX - PW) / 2, y0 = j * PY + (PY - PL) / 2;
    // rest: a swell centred on R2C2, falling away unevenly towards the far corner
    const h0 = 0.4 + 10 * Math.exp(-(((i - 1) ** 2) / 1.6 + ((j - 1) ** 2) / 0.9)) + 2.5 * Math.exp(-(((i - 4) ** 2) / 0.8 + (j ** 2) / 0.6));
    mk("path", { d: poly(ringAt(P, rrect(x0 - 1.4, y0 - 1.4, x0 + PW + 1.4, y0 + PL + 1.4, 4.4, 4), 0)), class: "nf lo" }, floor);
    const grp = mk("g", {}, g);
    const [ring, inner] = rings(x0, y0, x0 + PW, y0 + PL, 4.2, 1.3);
    const body = solid(grp);
    const label = mk("path", { class: "nf lo" }, grp);
    const lens = flatDot(grp, C, 1.2, "dot off");
    cells.push({ i, j, x0, y0, h0, grp, ring, inner, body, label, lens, sp: spring(h0, { eps: 0.03 }), drawn: NaN });
  }
  const restPick = cells.reduce((a, b) => (b.h0 > a.h0 ? b : a));
  let pick = restPick;

  function draw(c) {
    const z = Math.max(0, c.sp.x);
    if (z === c.drawn) return;
    c.drawn = z;
    const top = z + TH;
    put(c.body, prism(P, front, c.ring, c.inner, z, top));
    // the IMEI label on the back of the phone, and the camera lens at its top corner
    c.label.setAttribute("d", poly(ringAt(P, rrect(c.x0 + 3.2, c.y0 + 12, c.x0 + PW - 3.2, c.y0 + 20, 1.2, 3), top)));
    place(c.lens, P(c.x0 + 4, c.y0 + 4.2, top));
  }

  // depth along the view: 0.61 per unit of x + y, 0.5 per unit of height, at the 2:1 camera
  const depth = (c) => 0.612 * (c.x0 + c.y0) + 0.5 * Math.max(0, c.sp.x);
  let order = cells.slice();
  function resort() {
    const next = cells.slice().sort((a, b) => depth(a) - depth(b));
    if (next.every((c, k) => c === order[k])) return;
    order = next;
    for (const c of order) g.append(c.grp);
  }

  const B = register(stage, (dt) => {
    let m = false;
    for (const c of cells) { if (stepS(c.sp, dt)) m = true; draw(c); }
    resort();
    return m;
  });
  bag.add(B.unregister);

  function retarget() {
    let best = restPick;
    if (over) {
      let d = Infinity;
      for (const c of cells) {
        const dist = Math.hypot(c.x0 + PW / 2 - over[0], c.y0 + PL / 2 - over[1]);
        c.sp.t = LMAX * falloff(dist / R);
        if (dist < d) { d = dist; best = c; }
      }
    } else for (const c of cells) c.sp.t = c.h0;
    if (best !== pick) { pick.body.sil.classList.remove("hi"); pick = best; }
    pick.body.sil.classList.add("hi");
    read.textContent = over ? `R${pick.j + 1}C${pick.i + 1}` : "rest";
    B.wake();
  }

  bag.add(pointer(stage, {
    move: ([sx, sy]) => {
      const [x, y] = unproj(C, sx, sy, 0);
      over = x < -M - 8 || y < -M - 8 || x > EX + M + 8 || y > EY + M + 8 ? null : [clamp(x, 0, EX), clamp(y, 0, EY)];
      retarget();
    },
    leave: () => { over = null; retarget(); },
  }));
  bag.add(() => svg.replaceChildren());

  retarget();
  return { set: (v) => { R = v * PX; if (over) retarget(); }, destroy: bag.dispose };
}

hairline({
  name: "tray",
  means: "Fifteen phones in a 3 × 5 tray: the ones near the pointer lift out of their slots to be read.",
  rules: [1, 3, 5, 9],
  range: [0.9, 1.7, 2.8],
  tour: [[150, 150], [230, 190], [270, 130], null],
  mount,
});
})();
