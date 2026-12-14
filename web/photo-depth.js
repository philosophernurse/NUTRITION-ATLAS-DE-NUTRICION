'use strict';

(() => {
  const xr = navigator.xr;
  const controls = document.getElementById('depth-controls');
  if (!xr || !controls) return;

  const start = document.getElementById('start-depth');
  const overlay = document.getElementById('depth-overlay');
  const sample = document.getElementById('depth-sample');
  const cancel = document.getElementById('depth-cancel');
  const instructions = document.getElementById('depth-instruction');
  const status = document.getElementById('depth-status');
  const tr = (en, es) => document.documentElement.lang === 'es' ? es : en;
  let active;
  let ready = false;

  xr.isSessionSupported('immersive-ar').then(supported => {
    controls.hidden = !supported;
  }).catch(() => {});

  function announceStep(firstPoint) {
    instructions.textContent = firstPoint
      ? tr('Aim at the top of the food and hold still. Mark the center when ready.', 'Apunte a la parte superior del alimento y sostenga el dispositivo sin moverlo. Marque el centro cuando esté listo.')
      : tr('Aim at the plate surface next to the food and hold still. Mark the center when ready.', 'Apunte a la superficie del plato junto al alimento y sostenga el dispositivo sin moverlo. Marque el centro cuando esté listo.');
  }

  function worldPoint(view, depth) {
    const projection = view.projectionMatrix;
    const x = projection[8] * depth / projection[0];
    const y = projection[9] * depth / projection[5];
    const m = view.transform.matrix;
    return [m[0] * x + m[4] * y - m[8] * depth + m[12],
      m[1] * x + m[5] * y - m[9] * depth + m[13],
      m[2] * x + m[6] * y - m[10] * depth + m[14]];
  }

  function stablePoint(frames) {
    if (frames.length < 6) return null;
    const center = [0, 1, 2].map(axis => frames.map(p => p[axis]).sort((a, b) => a - b)[3]);
    return frames.every(p => Math.hypot(...p.map((value, axis) => value - center[axis])) < 0.012) ? center : null;
  }

  function unavailable() {
    status.textContent = tr('A usable depth reading is unavailable. Enter height with a ruler or a scaled side photo, or confirm the portion manually.',
      'No se obtuvo una lectura de profundidad válida. Ingrese la altura medida con una regla o una foto lateral con escala, o confirme la porción manualmente.');
  }

  start.addEventListener('click', async () => {
    if (start.disabled) return;
    start.disabled = true;
    status.textContent = '';
    let session;
    let basePoint;
    let point;
    let frames = [];
    let lastTime = 0;
    let finished = false;
    const teardown = () => {
      overlay.hidden = true;
      start.disabled = false;
      sample.disabled = true;
      ready = false;
      active = null;
    };

    try {
      session = await xr.requestSession('immersive-ar', {
        requiredFeatures: ['depth-sensing', 'dom-overlay'],
        domOverlay: {root: overlay},
        depthSensing: {usagePreference: ['cpu-optimized'], formatPreference: ['float32', 'luminance-alpha']},
      });
      if (session.depthUsage !== 'cpu-optimized' || !session.domOverlayState) throw Error('Unsupported depth mode');
      const space = await session.requestReferenceSpace('local');
      active = session;
      overlay.hidden = false;
      announceStep(false);
      function step(time, frame) {
        if (session !== active) return;
        session.requestAnimationFrame(step);
        let next;
        try {
          const view = frame.getViewerPose(space)?.views[0];
          const depth = view && frame.getDepthInformation(view)?.getDepthInMeters(0.5, 0.5);
          if (depth >= 0.15 && depth <= 1.5) next = worldPoint(view, depth);
        } catch {}
        if (!next?.every(Number.isFinite) || time - lastTime > 250) frames = [];
        if (next?.every(Number.isFinite)) {
          frames.push(next);
          if (frames.length > 6) frames.shift();
          lastTime = time;
        }
        point = stablePoint(frames);
        ready = !!point;
        sample.disabled = !ready;
      }
      const mark = async () => {
        if (!ready || !point || finished) return;
        if (!basePoint) {
          basePoint = point;
          frames = [];
          point = null;
          ready = false;
          sample.disabled = true;
          announceStep(true);
          return;
        }
        const height = 100 * (point[1] - basePoint[1]);
        if (height < 0.5 || height > 35 || Math.hypot(point[0] - basePoint[0], point[2] - basePoint[2]) > 0.35) {
          unavailable();
        } else {
          document.dispatchEvent(new CustomEvent('atlas-depth-height', {detail: Math.round(height * 10) / 10}));
          status.textContent = tr('Estimated height entered. Check it before estimating the amount.', 'Se ingresó la altura estimada. Revísela antes de estimar la cantidad.');
        }
        finished = true;
        await session.end().catch(teardown);
      };
      const stop = () => session.end().catch(teardown);
      sample.addEventListener('click', mark);
      cancel.addEventListener('click', stop);
      session.addEventListener('end', () => {
        sample.removeEventListener('click', mark);
        cancel.removeEventListener('click', stop);
        teardown();
        start.focus();
      }, {once: true});
      session.requestAnimationFrame(step);
    } catch {
      await session?.end().catch(() => {});
      teardown();
      unavailable();
    }
  });
  overlay.addEventListener('beforexrselect', event => event.preventDefault());
  document.addEventListener('atlas-diary-reset', () => {
    if (active) active.end().catch(() => {});
    status.textContent = '';
  });
})();
