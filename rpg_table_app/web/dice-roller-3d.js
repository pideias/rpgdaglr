(function () {
  'use strict';

  const MAX_DICE = 5;
  const REST_Y = 0.66;
  const GRAVITY = 0.012;
  const LIMIT_X = 4.3;
  const LIMIT_Z = 1.35;
  const DEFAULT_HINT = 'Escolha um dado na barra para trazê-lo à mesa';
  const games = new Map();
  let diceAudioContext;

  const clamp = (value, min, max) => Math.min(max, Math.max(min, value));

  function playRollSound() {
    try {
      const AudioContextType = window.AudioContext || window.webkitAudioContext;
      if (!AudioContextType) return;
      diceAudioContext ||= new AudioContextType();
      const audio = diceAudioContext;
      if (audio.state === 'suspended') void audio.resume().catch(() => {});
      const now = audio.currentTime;
      const master = audio.createGain();
      master.gain.setValueAtTime(0.48, now);
      master.connect(audio.destination);

      const noiseBuffer = audio.createBuffer(1, Math.ceil(audio.sampleRate * 0.075), audio.sampleRate);
      const noise = noiseBuffer.getChannelData(0);
      for (let i = 0; i < noise.length; i++) noise[i] = Math.random() * 2 - 1;

      // A soft rolling rattle followed by a few lighter wooden clacks.
      const hits = [0, 0.085, 0.19, 0.31, 0.46, 0.62];
      hits.forEach((offset, index) => {
        const source = audio.createBufferSource();
        const filter = audio.createBiquadFilter();
        const envelope = audio.createGain();
        const start = now + offset;
        const duration = index === 0 ? 0.09 : 0.045;
        source.buffer = noiseBuffer;
        filter.type = 'bandpass';
        filter.frequency.setValueAtTime(index === hits.length - 1 ? 950 : 1450 + Math.random() * 500, start);
        filter.Q.setValueAtTime(0.8, start);
        envelope.gain.setValueAtTime(0.0001, start);
        envelope.gain.exponentialRampToValueAtTime(index === 0 ? 0.12 : 0.075, start + 0.003);
        envelope.gain.exponentialRampToValueAtTime(0.0001, start + duration);
        source.connect(filter);
        filter.connect(envelope);
        envelope.connect(master);
        source.start(start, 0, duration);
        source.stop(start + duration);
      });

      const thud = audio.createOscillator();
      const thudEnvelope = audio.createGain();
      thud.type = 'sine';
      thud.frequency.setValueAtTime(145, now);
      thud.frequency.exponentialRampToValueAtTime(72, now + 0.13);
      thudEnvelope.gain.setValueAtTime(0.0001, now);
      thudEnvelope.gain.exponentialRampToValueAtTime(0.09, now + 0.006);
      thudEnvelope.gain.exponentialRampToValueAtTime(0.0001, now + 0.14);
      thud.connect(thudEnvelope);
      thudEnvelope.connect(master);
      thud.start(now);
      thud.stop(now + 0.15);
      master.gain.setValueAtTime(0.48, now + 0.7);
      master.gain.exponentialRampToValueAtTime(0.0001, now + 0.9);
      window.setTimeout(() => master.disconnect(), 950);
    } catch (_) {
      // Sound is optional; never interrupt a dice roll if audio is unavailable.
    }
  }

  function woodTexture() {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 512;
    const ctx = canvas.getContext('2d');
    const base = ctx.createLinearGradient(0, 0, 512, 0);
    base.addColorStop(0, '#2a170d');
    base.addColorStop(0.25, '#5f3821');
    base.addColorStop(0.6, '#3a2315');
    base.addColorStop(1, '#23130b');
    ctx.fillStyle = base;
    ctx.fillRect(0, 0, 512, 512);
    for (let i = 0; i < 90; i++) {
      const y = Math.random() * 512;
      ctx.strokeStyle = `rgba(${i % 3 ? '12,6,3' : '180,120,70'},${Math.random() * 0.25})`;
      ctx.lineWidth = Math.random() * 3 + 0.4;
      ctx.beginPath();
      ctx.moveTo(0, y);
      ctx.bezierCurveTo(150, y - 16, 340, y + 14, 512, y + (Math.random() - 0.5) * 10);
      ctx.stroke();
    }
    const texture = new THREE.CanvasTexture(canvas);
    texture.colorSpace = THREE.SRGBColorSpace;
    return texture;
  }

  function feltTexture() {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 512;
    const ctx = canvas.getContext('2d');
    ctx.fillStyle = '#1b1c21';
    ctx.fillRect(0, 0, 512, 512);
    for (let i = 0; i < 14000; i++) {
      const shade = 30 + Math.floor(Math.random() * 30);
      ctx.fillStyle = `rgba(${shade},${shade},${shade + 3},${Math.random() * 0.25})`;
      ctx.fillRect(Math.random() * 512, Math.random() * 512, Math.random() * 2 + 0.3, Math.random() * 2 + 0.3);
    }
    const texture = new THREE.CanvasTexture(canvas);
    texture.colorSpace = THREE.SRGBColorSpace;
    texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
    texture.repeat.set(2, 1);
    return texture;
  }

  function faceTexture(text) {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 128;
    const ctx = canvas.getContext('2d');
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.font = `900 ${text.length > 1 ? 58 : 76}px Arial`;
    ctx.lineWidth = 12;
    ctx.strokeStyle = '#0b0c10';
    ctx.strokeText(text, 64, 66);
    ctx.fillStyle = '#f4f5f8';
    ctx.fillText(text, 64, 66);
    const texture = new THREE.CanvasTexture(canvas);
    texture.colorSpace = THREE.SRGBColorSpace;
    return texture;
  }

  function genericFaces(geometry) {
    const flat = geometry.toNonIndexed();
    const position = flat.attributes.position;
    const groups = new Map();
    for (let i = 0; i < position.count; i += 3) {
      const a = new THREE.Vector3().fromBufferAttribute(position, i);
      const b = new THREE.Vector3().fromBufferAttribute(position, i + 1);
      const c = new THREE.Vector3().fromBufferAttribute(position, i + 2);
      const normal = new THREE.Vector3().subVectors(b, a).cross(new THREE.Vector3().subVectors(c, a)).normalize();
      const key = [normal.x, normal.y, normal.z].map((v) => v.toFixed(2)).join(',');
      if (!groups.has(key)) groups.set(key, { normal, center: new THREE.Vector3(), count: 0 });
      const group = groups.get(key);
      group.center.add(a).add(b).add(c);
      group.count += 3;
    }
    return [...groups.values()].map((group) => {
      const center = group.center.multiplyScalar(1 / group.count);
      const normal = group.normal.dot(center) < 0 ? group.normal.negate() : group.normal;
      return { normal, center };
    });
  }

  function trapezohedron() {
    const radius = 0.86;
    const apexY = 1.0;
    const ringY = 0.12;
    const top = new THREE.Vector3(0, apexY, 0);
    const bottom = new THREE.Vector3(0, -apexY, 0);
    const upper = [];
    const lower = [];
    for (let i = 0; i < 5; i++) {
      const a = (i / 5) * Math.PI * 2;
      const b = ((i + 0.5) / 5) * Math.PI * 2;
      upper.push(new THREE.Vector3(Math.cos(a) * radius, ringY, Math.sin(a) * radius));
      lower.push(new THREE.Vector3(Math.cos(b) * radius, -ringY, Math.sin(b) * radius));
    }
    const kites = [];
    for (let i = 0; i < 5; i++) kites.push([top, upper[i], lower[i], upper[(i + 1) % 5]]);
    for (let i = 0; i < 5; i++) kites.push([bottom, lower[i], upper[(i + 1) % 5], lower[(i + 1) % 5]]);

    const positions = [];
    const faces = kites.map((k) => {
      const center = k[0].clone().add(k[1]).add(k[2]).add(k[3]).multiplyScalar(0.25);
      const normal = new THREE.Vector3().subVectors(k[1], k[0]).cross(new THREE.Vector3().subVectors(k[2], k[0])).normalize();
      if (normal.dot(center) < 0) normal.negate();
      [[k[0], k[1], k[2]], [k[0], k[2], k[3]]].forEach((tri) => tri.forEach((p) => positions.push(p.x, p.y, p.z)));
      return { normal, center };
    });
    const geometry = new THREE.BufferGeometry();
    geometry.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
    geometry.computeVertexNormals();
    return { geometry, faces };
  }

  function buildGeometry(sides) {
    if (sides === 10 || sides === 100) return trapezohedron();
    let geometry;
    if (sides === 4) geometry = new THREE.TetrahedronGeometry(0.9, 0);
    else if (sides === 6) geometry = new THREE.BoxGeometry(1.3, 1.3, 1.3);
    else if (sides === 8) geometry = new THREE.OctahedronGeometry(0.95, 0);
    else if (sides === 12) geometry = new THREE.DodecahedronGeometry(0.92, 0);
    else geometry = new THREE.IcosahedronGeometry(0.95, 0);
    return { geometry, faces: genericFaces(geometry) };
  }

  function createDie(game, sides) {
    const built = buildGeometry(sides);
    const material = new THREE.MeshStandardMaterial({
      color: 0x2a3340, roughness: 0.32, metalness: 0.35, flatShading: true, side: THREE.DoubleSide,
    });
    const mesh = new THREE.Mesh(built.geometry, material);
    mesh.scale.setScalar(0.72);
    mesh.castShadow = true;
    const faces = built.faces.map((face, index) => {
      const value = sides === 100 ? index : index + 1;
      const label = sides === 100 ? String(index * 10).padStart(2, '0') : String(value);
      const size = sides === 4 ? 0.4 : 0.5;
      const decal = new THREE.Mesh(
        new THREE.PlaneGeometry(size, size),
        new THREE.MeshBasicMaterial({
          map: faceTexture(label), transparent: true, depthWrite: false, side: THREE.DoubleSide,
          polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2,
        }),
      );
      decal.position.copy(face.center).addScaledVector(face.normal, 0.012);
      decal.quaternion.setFromUnitVectors(new THREE.Vector3(0, 0, 1), face.normal);
      mesh.add(decal);
      return { normal: face.normal, value, decal };
    });
    mesh.position.set(0, REST_Y, 0);
    game.scene.add(mesh);
    const label = document.createElement('div');
    label.style.cssText = 'position:absolute;display:none;box-sizing:border-box;transform:translate(-50%,-100%);min-width:62px;min-height:50px;padding:11px 8px 4px;border-radius:3px;background:linear-gradient(155deg,rgba(35,33,33,.96),rgba(12,12,13,.88));box-shadow:0 3px 10px rgba(0,0,0,.55);color:#f4f5f7;pointer-events:none;z-index:4;white-space:nowrap;align-items:center;justify-content:center;';
    const resultDetail = document.createElement('span');
    resultDetail.style.cssText = 'position:absolute;top:3px;left:5px;display:none;color:#f4f5f7;font:600 10px Arial,sans-serif;line-height:1;';
    const resultValue = document.createElement('span');
    resultValue.style.cssText = 'color:#f4f5f7;font:400 36px/1 Arial,sans-serif;text-align:center;';
    label.append(resultDetail, resultValue);
    game.host.appendChild(label);
    return {
      mesh, label, resultDetail, resultValue, sides, faces, state: 'idle', pending: null, total: null, modifier: 0, inFlight: false,
      dragging: false, quiet: 0, flight: 0, snap: null, lastClient: null, lastTime: 0,
      vel: new THREE.Vector3(), spin: new THREE.Vector3(),
      throwVel: new THREE.Vector3(), throwSpin: new THREE.Vector3(),
    };
  }

  function disposeDie(game, die) {
    die.label.remove();
    game.scene.remove(die.mesh);
    die.mesh.geometry.dispose();
    die.mesh.material.dispose();
    die.mesh.children.forEach((child) => {
      child.geometry.dispose();
      child.material.map.dispose();
      child.material.dispose();
    });
  }

  function flash(game, message) {
    game.hint.textContent = message;
    clearTimeout(game.flashTimer);
    game.flashTimer = setTimeout(() => { game.hint.textContent = DEFAULT_HINT; }, 1800);
  }

  function setNdc(game, event) {
    const rect = game.renderer.domElement.getBoundingClientRect();
    game.pointer.set(
      ((event.clientX - rect.left) / rect.width) * 2 - 1,
      -((event.clientY - rect.top) / rect.height) * 2 + 1,
    );
    game.raycaster.setFromCamera(game.pointer, game.camera);
  }

  function moveDie(game, die, event) {
    setNdc(game, event);
    const point = new THREE.Vector3();
    if (!game.raycaster.ray.intersectPlane(game.dragPlane, point)) return;
    const now = performance.now();
    const dt = Math.max(now - die.lastTime, 1);
    const x = clamp(point.x, -LIMIT_X, LIMIT_X);
    const z = clamp(point.z, -LIMIT_Z, LIMIT_Z);
    const dx = x - die.mesh.position.x;
    const dz = z - die.mesh.position.z;
    die.mesh.position.x = x;
    die.mesh.position.z = z;
    const cx = event.clientX - die.lastClient.x;
    const cy = event.clientY - die.lastClient.y;
    const frames = 16 / dt;
    die.throwVel.lerp(new THREE.Vector3(dx * frames, 0, dz * frames), 0.5);
    die.throwSpin.lerp(new THREE.Vector3(cy * frames * 0.05, cx * frames * 0.05, 0), 0.5);
    die.mesh.rotation.y += cx * 0.012;
    die.mesh.rotation.x += cy * 0.012;
    die.lastClient = { x: event.clientX, y: event.clientY };
    die.lastTime = now;
  }

  function pointerDown(game, event) {
    setNdc(game, event);
    const meshes = game.dice.filter((die) => !die.inFlight).map((die) => die.mesh);
    const hit = game.raycaster.intersectObjects(meshes, false)[0];
    if (!hit) return;
    const die = game.dice.find((item) => item.mesh === hit.object);
    if (!die) return;
    event.preventDefault();
    try { game.renderer.domElement.setPointerCapture(event.pointerId); } catch (_) { /* synthetic events */ }
    game.activeDie = die;
    die.dragging = true;
    die.state = 'dragging';
    die.pending = null;
    die.total = null;
    die.snap = null;
    die.label.style.display = 'none';
    die.vel.set(0, 0, 0);
    die.spin.set(0, 0, 0);
    die.throwVel.set(0, 0, 0);
    die.throwSpin.set(0, 0, 0);
    die.lastClient = { x: event.clientX, y: event.clientY };
    die.lastTime = performance.now();
    game.renderer.domElement.style.cursor = 'grabbing';
    game.hint.textContent = 'Solte para lançar';
  }

  function pointerMove(game, event) {
    const die = game.activeDie;
    if (!die || !die.dragging) return;
    event.preventDefault();
    moveDie(game, die, event);
  }

  function pointerUp(game) {
    const die = game.activeDie;
    if (!die || !die.dragging) return;
    game.activeDie = null;
    die.dragging = false;
    game.renderer.domElement.style.cursor = 'grab';
    if (performance.now() - die.lastTime > 80) die.throwVel.set(0, 0, 0);
    die.vel.copy(die.throwVel).clampLength(0, 0.55);
    die.vel.y = 0.16;
    die.spin.copy(die.throwSpin).clampLength(0, 0.6);
    if (die.spin.length() < 0.08) die.spin.set(Math.random() - 0.5, Math.random() - 0.5, Math.random() - 0.5).multiplyScalar(0.2);
    die.state = 'flying';
    die.quiet = 0;
    die.flight = 0;
    die.inFlight = true;
    game.hint.textContent = 'Rolando…';
    game.throwSeq = (game.throwSeq || 0) + 1;
    die.throwId = game.throwSeq;
    game.pendingThrows.set(die.throwId, die);
    if (game.onThrow) game.onThrow(die.sides, die.throwId);
  }

  function beginSnap(die) {
    const target = die.faces.find((face) => face.value === die.pending);
    if (!target) return false;
    const m = die.mesh;
    const world = target.normal.clone().applyQuaternion(m.quaternion).normalize();
    const align = new THREE.Quaternion().setFromUnitVectors(world, new THREE.Vector3(0, 1, 0));
    const to = new THREE.Quaternion().multiplyQuaternions(align, m.quaternion);
    die.snap = { from: m.quaternion.clone(), to, t: 0 };
    die.state = 'snapping';
    return true;
  }

  function finishSnap(game, die) {
    die.state = 'settled';
    die.snap = null;
    die.inFlight = false;
    const box = new THREE.Box3().setFromObject(die.mesh);
    die.mesh.position.y -= box.min.y;
    if (die.total != null) {
      die.resultValue.textContent = String(die.total);
      if (die.modifier !== 0) {
        const operator = die.modifier > 0 ? '+' : '−';
        die.resultDetail.textContent = `${die.raw} ${operator} ${Math.abs(die.modifier)}`;
        die.resultDetail.style.display = 'block';
      } else {
        die.resultDetail.textContent = '';
        die.resultDetail.style.display = 'none';
      }
      die.label.style.display = 'flex';
    }
    game.hint.textContent = 'Arraste um dado para rolar de novo';
  }

  function step(game, die, dt) {
    const m = die.mesh;
    if (die.state === 'flying') {
      die.vel.y -= GRAVITY * dt;
      m.position.addScaledVector(die.vel, dt);
      if (m.position.y < REST_Y) {
        m.position.y = REST_Y;
        die.vel.y = Math.abs(die.vel.y) * 0.4;
        die.vel.x *= 0.82;
        die.vel.z *= 0.82;
        die.spin.multiplyScalar(0.82);
      }
      if (Math.abs(m.position.x) > LIMIT_X) {
        m.position.x = Math.sign(m.position.x) * LIMIT_X;
        die.vel.x *= -0.55;
        die.spin.z *= -0.6;
      }
      if (Math.abs(m.position.z) > LIMIT_Z) {
        m.position.z = Math.sign(m.position.z) * LIMIT_Z;
        die.vel.z *= -0.55;
        die.spin.x *= -0.6;
      }
      die.flight += dt;
      const slide = Math.pow(0.965, dt);
      die.vel.x *= slide;
      die.vel.z *= slide;
      die.spin.multiplyScalar(Math.pow(0.96, dt));
      m.rotation.x += die.spin.x * dt;
      m.rotation.y += die.spin.y * dt;
      m.rotation.z += die.spin.z * dt;
      const energy = die.vel.length() + die.spin.length();
      const onFloor = m.position.y <= REST_Y + 0.01;
      die.quiet = energy < 0.03 && onFloor ? die.quiet + dt : 0;
      if (die.quiet > 18 || die.flight > 240) {
        die.state = 'waiting';
        die.quiet = 0;
        die.flight = 0;
        die.vel.set(0, 0, 0);
        die.spin.set(0, 0, 0);
      }
    }
    if (die.state === 'waiting' && die.pending != null && !beginSnap(die)) finishSnap(game, die);
    if (die.state === 'snapping') {
      die.snap.t = Math.min(1, die.snap.t + dt * 0.04);
      const e = die.snap.t * die.snap.t * (3 - 2 * die.snap.t);
      m.quaternion.copy(die.snap.from).slerp(die.snap.to, e);
      if (die.snap.t >= 1) finishSnap(game, die);
    }
  }

  function placeLabel(game, die) {
    if (die.label.style.display === 'none') return;
    const p = new THREE.Vector3(die.mesh.position.x, die.mesh.position.y + 0.95, die.mesh.position.z).project(game.camera);
    die.label.style.left = `${((p.x + 1) / 2) * game.host.clientWidth}px`;
    die.label.style.top = `${((1 - p.y) / 2) * game.host.clientHeight}px`;
  }

  function frame(game, time) {
    if (games.get(game.id) !== game) return;
    const dt = Math.min((time - (game.lastFrame || time)) / 16.67, 2.5);
    game.lastFrame = time;
    game.dice.forEach((die) => { if (!die.dragging) step(game, die, dt); });
    game.dice.forEach((die) => placeLabel(game, die));
    if (game.host.style.display !== 'none') game.renderer.render(game.scene, game.camera);
    requestAnimationFrame((next) => frame(game, next));
  }

  function resize(game) {
    const width = game.host.clientWidth;
    const height = game.host.clientHeight;
    if (!width || !height) return;
    game.renderer.setSize(width, height, false);
    game.camera.aspect = width / height;
    game.camera.updateProjectionMatrix();
  }

  function initThree(game) {
    const scene = game.scene = new THREE.Scene();
    const camera = game.camera = new THREE.PerspectiveCamera(34, 1, 0.1, 100);
    camera.position.set(0, 10.2, 4.6);
    camera.lookAt(0, 0, 0.25);

    const renderer = game.renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    renderer.outputColorSpace = THREE.SRGBColorSpace;
    const dom = renderer.domElement;
    dom.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;cursor:grab;';
    game.host.insertBefore(dom, game.host.firstChild);

    scene.add(new THREE.HemisphereLight(0xc9d4e3, 0x2a1a10, 1.5));
    const key = new THREE.DirectionalLight(0xffe2c4, 3.2);
    key.position.set(-3, 9, 4);
    key.castShadow = true;
    key.shadow.mapSize.set(1024, 1024);
    Object.assign(key.shadow.camera, { left: -7, right: 7, top: 4, bottom: -4, near: 1, far: 25 });
    key.shadow.camera.updateProjectionMatrix();
    scene.add(key);
    const fill = new THREE.PointLight(0x8fa6ff, 2.5, 18);
    fill.position.set(4, 4, -3);
    scene.add(fill);

    const floor = new THREE.Mesh(
      new THREE.BoxGeometry(10.6, 0.25, 4.6),
      new THREE.MeshStandardMaterial({ map: feltTexture(), roughness: 0.95, metalness: 0.02 }),
    );
    floor.position.y = -0.125;
    floor.receiveShadow = true;
    scene.add(floor);

    const wood = new THREE.MeshStandardMaterial({ map: woodTexture(), roughness: 0.5, metalness: 0.05 });
    [
      [0, 0.2, -2.45, 10.9, 0.5, 0.3],
      [0, 0.2, 2.45, 10.9, 0.5, 0.3],
      [-5.45, 0.2, 0, 0.3, 0.5, 5.2],
      [5.45, 0.2, 0, 0.3, 0.5, 5.2],
    ].forEach(([x, y, z, w, h, d]) => {
      const rail = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), wood);
      rail.position.set(x, y, z);
      rail.castShadow = true;
      rail.receiveShadow = true;
      scene.add(rail);
    });

    game.raycaster = new THREE.Raycaster();
    game.pointer = new THREE.Vector2();
    game.dragPlane = new THREE.Plane(new THREE.Vector3(0, 1, 0), -REST_Y);
    dom.addEventListener('pointerdown', (event) => pointerDown(game, event));
    dom.addEventListener('pointermove', (event) => pointerMove(game, event));
    dom.addEventListener('pointerup', () => pointerUp(game));
    dom.addEventListener('pointercancel', () => pointerUp(game));
    game.resizeObserver = new ResizeObserver(() => resize(game));
    game.resizeObserver.observe(game.host);
    resize(game);
  }

  function create(id) {
    const host = document.createElement('div');
    host.style.cssText = 'position:fixed;display:none;box-sizing:border-box;left:50%;bottom:84px;transform:translateX(-50%);width:min(760px,calc(100vw - 24px));height:min(262px,calc(100vh - 170px));min-height:200px;z-index:2147483000;overflow:hidden;border:7px solid #5a321d;border-radius:16px;background:#121418;box-shadow:0 18px 40px #000d;user-select:none;touch-action:none;';

    const header = document.createElement('div');
    header.style.cssText = 'position:absolute;top:0;left:0;right:0;height:40px;display:flex;align-items:center;justify-content:space-between;padding:0 8px;z-index:5;background:linear-gradient(#0c0d10dd,#0c0d1000);';
    const title = document.createElement('span');
    title.textContent = "DADOS - ARRASTE PARA A MESA - M\u00c1X. " + MAX_DICE;
    title.style.cssText = 'color:#a9abb2;font:700 11px Arial;letter-spacing:1.5px;';
    const actions = document.createElement('div');
    actions.style.cssText = 'display:flex;gap:6px;';
    const button = (label, tip, onClick) => {
      const el = document.createElement('button');
      el.type = 'button';
      el.textContent = label;
      el.title = tip;
      el.style.cssText = 'width:34px;height:30px;border:0;border-radius:8px;background:#2a2d35;color:#eee;font:700 18px Arial;cursor:pointer;';
      el.addEventListener('pointerdown', (event) => event.stopPropagation());
      el.addEventListener('click', (event) => { event.stopPropagation(); onClick(); });
      return el;
    };
    actions.append(
      button('⟲', 'Recolher todos os dados', () => clear(id)),
      button('×', 'Fechar bandeja', () => hide(id, true)),
    );
    header.append(title, actions);

    const resultText = document.createElement('div');
    resultText.style.cssText = 'position:absolute;top:44px;left:0;right:0;text-align:center;color:#f4f5f7;font:900 72px Arial;line-height:1;text-shadow:0 3px 14px #000;pointer-events:none;z-index:3;';

    const hint = document.createElement('div');
    hint.textContent = DEFAULT_HINT;
    hint.style.cssText = 'position:absolute;bottom:8px;left:0;right:0;text-align:center;color:#9a9ca3;font:700 11px Arial;letter-spacing:1.2px;pointer-events:none;z-index:3;';

    host.append(header, resultText, hint);
    const game = {
      id, host, resultText, hint, flashTimer: null, lastFrame: 0,
      dice: [], pendingThrows: new Map(), throwSeq: 0, activeDie: null, onThrow: null, onClose: null,
    };
    initThree(game);
    games.set(id, game);
    document.body.appendChild(host);
    requestAnimationFrame((time) => frame(game, time));
    return host;
  }

  function spawn(id, sides) {
    const game = games.get(id);
    if (!game) return false;
    show(id);
    if (game.dice.length >= MAX_DICE) {
      flash(game, `Limite de ${MAX_DICE} dados na mesa`);
      return false;
    }
    const die = createDie(game, sides);
    die.mesh.position.x = -3.1 + game.dice.length * 1.55;
    game.dice.push(die);
    game.hint.textContent = 'Clique no dado, arraste e solte para rolar';
    return true;
  }

  function result(id, throwId, raw, total) {
    const game = games.get(id);
    if (!game) return;
    const die = game.pendingThrows.get(throwId);
    if (!die) return;
    game.pendingThrows.delete(throwId);
    if (raw == null) {
      die.total = null;
      die.pending = -1;
      return;
    }
    die.raw = raw;
    die.total = total;
    die.modifier = total - raw;
    die.pending = die.sides === 100 ? Math.floor((raw - 1) / 10) : raw;
    if (die.sides === 100) {
      const face = die.faces.find((item) => item.value === die.pending);
      if (face) face.decal.material.map = faceTexture(String(raw));
    }
  }

  function clear(id) {
    const game = games.get(id);
    if (!game) return;
    game.dice.forEach((die) => disposeDie(game, die));
    game.dice = [];
    game.pendingThrows.clear();
    game.activeDie = null;
    game.resultText.textContent = '';
    game.hint.textContent = DEFAULT_HINT;
  }

  function show(id) {
    const game = games.get(id);
    if (game) game.host.style.display = 'block';
  }

  function hide(id, notify) {
    const game = games.get(id);
    if (!game) return;
    game.host.style.display = 'none';
    if (notify && game.onClose) game.onClose();
  }

  function setOnThrow(id, callback) {
    const game = games.get(id);
    if (game) game.onThrow = callback;
  }

  function setOnClose(id, callback) {
    const game = games.get(id);
    if (game) game.onClose = callback;
  }

  function destroy(id) {
    const game = games.get(id);
    if (!game) return;
    game.resizeObserver.disconnect();
    game.dice.forEach((die) => disposeDie(game, die));
    game.renderer.dispose();
    game.host.remove();
    games.delete(id);
  }

  window.rpgDice3dCreate = create;
  window.rpgDice3dPlayRollSound = playRollSound;
  window.rpgDice3dSpawn = spawn;
  window.rpgDice3dSetOnThrow = setOnThrow;
  window.rpgDice3dSetOnClose = setOnClose;
  window.rpgDice3dResult = result;
  window.rpgDice3dClear = clear;
  window.rpgDice3dShow = show;
  window.rpgDice3dHide = hide;
  window.rpgDice3dDestroy = destroy;
})();
