/* The engine makes its graphics programs one after the other and waits for each: on Windows that is most of a first visit. This asks for many
 * at once while the models still download, on a canvas nobody sees. The browser remembers them, so the engine finds them ready. First those
 * that the hall needs; the room starts to draw when they are done (room.soon). Those of the shops follow once someone is inside.
 * tools/shaders.json is written by tests/record.mjs; without it, or with a program that no longer fits, everything works, only slower. */
window.early = (async () => {
  const t0 = performance.now(), r = await fetch('shaders.json'); if (!r.ok) return 0;
  const { asked, how, lines, programs, first } = await r.json(), text = (n) => { const o = []; for (let i = 0; i < n.length; i += 2) for (let k = 0; k < n[i + 1]; k++) o.push(lines[n[i] + k]); return o.join('\n'); }, raw = WebGL2RenderingContext.prototype, pause = (ms) => new Promise((ok) => setTimeout(ok, ms));
  // The first context of a browser that has just started is sometimes lost at once: then all of it again with a new one.
  const make = async (list, rest, again = 3) => {
    const gl = document.createElement('canvas').getContext('webgl2', how); if (!gl) return false; const ext = gl.getExtension('KHR_parallel_shader_compile'); for (const e of asked) gl.getExtension(e);      // the same ones as the engine, or the programs count as different
    for (let i = 0, by = rest ? 1 : 24; i < list.length; i += by) {
      const made = list.slice(i, i + by).map(([s, a, v]) => { const p = gl.createProgram(); s.forEach((n, i) => { const h = gl.createShader(i ? gl.FRAGMENT_SHADER : gl.VERTEX_SHADER); raw.shaderSource.call(gl, h, text(n)); gl.compileShader(h); raw.attachShader.call(gl, p, h); }); for (const [i, n] of a) gl.bindAttribLocation(p, i, n); if (v) gl.transformFeedbackVaryings(p, v[0], v[1]); gl.linkProgram(p); return p; });
      gl.flush(); while (ext && !gl.isContextLost() && made.some((p) => !gl.getProgramParameter(p, ext.COMPLETION_STATUS_KHR))) await pause(rest ? 60 : 15); if (gl.isContextLost()) { window.earlyLost = (window.earlyLost ?? 0) + 1; return again > 0 && make(list, rest, again - 1); } if (rest) await pause(60);
    }
    gl.getExtension('WEBGL_lose_context')?.loseContext(); return true;
  };
  await make(programs.slice(0, first ?? programs.length)); const ms = Math.round(performance.now() - t0); window.earlyTook = [first ?? programs.length, ms];
  (async () => { while (!window.room?.started) await pause(300); await pause(1500); await make(programs.slice(first ?? programs.length), true); window.earlyRest = Math.round(performance.now()); })().catch(() => {});
  return ms;
})().catch((e) => { console.warn('early shaders:', e.message); return 0; }).then((v) => { window.earlyDone = true; return v; });
