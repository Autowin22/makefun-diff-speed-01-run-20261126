// makefun-diff 1.0.0 compatible solver with native WASM core and pure JS fallback

const KEEP = "=";
const DELETE = "-";
const INSERT = "+";
const FORMAT = "makefun-diff/1";
const CONTEXT = 3;

// Embedded base64 of myers-o3.wasm
const WASM_B64 = "AGFzbQEAAAABCwFgBn9/f39/fwF/AwIBAAUEAQCACAcOAgNtZW0CAARkaWZmAAAKugkBtwkCDX8CfgNAAkAgASAHTA0AIAMgC0wNACAAIAdBAnRqKAIAIAIgC0ECdGooAgBHDQAgB0EBaiEHIAtBAWohCwwBCwsgBCAHNgIAIAEgB0wgAyALTHEEQCAHQQBKBEAgBUEANgIAIAVBBGogBzYCAEEBDwVBAA8LAAtBfyELIAEgA2ohEkEBIQcDQAJAIAcgEkoNACAErSAHQQFqrSITIBN+QgKGfKciCT8AIgZBEHRLBEAgCSAGQRB0a0H//wNqQRB2QAAaCyAErSITIAetIhQgFH5CAoZ8pyERIAdBAWsiDK0gDK1+QgKGIBN8pyIPKAIAGkEAIAdrIQkDQCAHIAlOBEBBACENQQAhDiAJQQFrIgZBACAMa04gBiAMTHEEQCAPIAYgDGpBAnRqKAIAIhAgAUggEEEATnEhDQsgCUEBaiIGQQAgDGtOIAYgDExxBEAgDyAGIAxqQQJ0aigCACIIQQFrIAlrIANIIAhBAE5xIQ4LIA0gDnIEQCANBEAgDgR/IBBBAWoiBiAIIAYgCE4bBSAQQQFqCyEICyAIIAlrIQYDQAJAIAEgCEwNACADIAZMDQAgACAIQQJ0aigCACACIAZBAnRqKAIARw0AIAhBAWohCCAGQQFqIQYMAQsLIBEgByAJakECdGogCDYCACABIAhMIAMgBkxxBEAgByELIAkhCgwECwUgESAHIAlqQQJ0akF/NgIACyAMIAlBA2oiCE4EfyAPIAggDGpBAnRqKAIABUF/CyEIIAlBAmohCQwBCwsgB0EBaiEHDAELCyALQQBIBEBBfw8LQQAhBiAKIQkgASEIIAshBwNAIAdBAExFBEAgBK0gB0EBayICrSACrX5CAoZ8pyEAIAlBAWsiCkEAIAJrTgR/IAAgAiAKakECdGooAgAFQX8LIQsgCUEBaiIKIAJMBH8gACACIApqQQJ0aigCAAVBfwsiCkEBayAJayADSCAKQQBOcSEAIAggC0EBaiICIAogASALSiALQQBOcQR/IAIgCk5BASAAGwVBAAsiAhtrIgBBAEoEQCAFIAZBA3RqIghBADYCACAIQQRqIAA2AgAgBkEBaiEGCyAFIAZBA3RqIgBBAUECIAIbNgIAIABBBGpBATYCACAGQQFqIQYgCyAKIAIbIQggCUEBayAJQQFqIAIbIQkgB0EBayEHDAELC0EAIQogCEEASgRAIAUgBkEDdGoiAEEANgIAIABBBGogCDYCACAGQQFqIQYLIAZBAWshAwNAIAMgCkxFBEAgBSAKQQN0aiIEKAIAIQIgBEEEaiIHKAIAIQEgBSADQQN0aiIIQQRqIgkoAgAhACAEIAgoAgA2AgAgByAANgIAIAggAjYCACAJIAE2AgAgCkEBaiEKIANBAWshAwwBCwsgBkUEQEEADwtBACEEIAUoAgAhAiAFQQRqKAIAIQNBASEKA0AgBiAKTEUEQCAFIApBA3RqIgBBBGooAgAhASACIAAoAgAiAEYEfyABIANqBSAFIARBA3RqIgggAjYCACAIQQRqIAM2AgAgBEEBaiEEIAAhAiABCyEDIApBAWohCgwBCwsgBSAEQQN0aiIAIAI2AgAgAEEEaiADNgIAIARBAWoL";

let wasmDiffFn = null;
let wasmMemory = null;

try {
  const bytes = Buffer.from(WASM_B64, "base64");
  const mod = new WebAssembly.Module(bytes);
  const instance = new WebAssembly.Instance(mod, {});
  wasmMemory = instance.exports.mem;
  wasmDiffFn = instance.exports.diff;
} catch (e) {
  wasmDiffFn = null;
}

function tokenize(text) {
  const parts = text.split("\n");
  const lines = [];
  const last = parts.length - 1;
  for (let i = 0; i < last; i++) lines.push(`${parts[i]}\n`);
  if (parts[last] !== "") lines.push(parts[last]);
  return lines;
}

function tokenizeAndIntern(oldText, newText) {
  const oldRaw = tokenize(oldText);
  const newRaw = tokenize(newText);
  
  const nonLastMap = new Map();
  const lastMap = new Map();
  let nextId = 0;

  function getId(str, isLast) {
    const map = isLast ? lastMap : nonLastMap;
    let id = map.get(str);
    if (id === undefined) {
      id = nextId++;
      map.set(str, id);
    }
    return id;
  }

  const a = new Int32Array(oldRaw.length);
  for (let i = 0; i < oldRaw.length; i++) {
    const s = oldRaw[i];
    const isLast = (i === oldRaw.length - 1) && !s.endsWith("\n");
    a[i] = getId(s, isLast);
  }

  const b = new Int32Array(newRaw.length);
  for (let i = 0; i < newRaw.length; i++) {
    const s = newRaw[i];
    const isLast = (i === newRaw.length - 1) && !s.endsWith("\n");
    b[i] = getId(s, isLast);
  }
  return { a, b, oldLines: oldRaw, newLines: newRaw };
}

function computeMyersRuns(a, b) {
  const n = a.length;
  const m = b.length;
  const maxEdit = n + m;
  
  const vRows = [];
  let x = 0;
  let y = 0;
  while (x < n && y < m && a[x] === b[y]) {
    x++;
    y++;
  }
  vRows.push(new Int32Array([x]));
  
  if (x >= n && y >= m) {
    return x > 0 ? [{ kindNum: 0, count: x }] : [];
  }

  let finalD = -1;
  let finalKend = 0;

  for (let d = 1; d <= maxEdit; d++) {
    const row = new Int32Array(2 * d + 1);
    row.fill(-1);
    const prevRow = vRows[d - 1];
    
    for (let k = -d; k <= d; k += 2) {
      const prevKIndex = k - 1;
      const nextKIndex = k + 1;
      
      const canRemove = prevKIndex >= -(d - 1) && prevKIndex <= (d - 1) && prevRow[prevKIndex + (d - 1)] !== -1 && prevRow[prevKIndex + (d - 1)] < n;
      const canAdd = nextKIndex >= -(d - 1) && nextKIndex <= (d - 1) && prevRow[nextKIndex + (d - 1)] !== -1 && (prevRow[nextKIndex + (d - 1)] - 1 - k) < m;
      
      const removeX = canRemove ? prevRow[prevKIndex + (d - 1)] : -1;
      const addX = canAdd ? prevRow[nextKIndex + (d - 1)] : -1;
      
      if (!canRemove && !canAdd) continue;
      
      const byDeletion = canRemove ? removeX + 1 : -2;
      const byInsertion = canAdd ? addX : -2;
      
      let curX = byDeletion >= byInsertion ? removeX + 1 : addX;
      let curY = curX - k;
      while (curX < n && curY < m && a[curX] === b[curY]) {
        curX++;
        curY++;
      }
      
      row[k + d] = curX;
      
      if (curX >= n && curY >= m) {
        finalD = d;
        finalKend = k;
        vRows.push(row);
        break;
      }
    }
    vRows.push(row);
    if (finalD !== -1) break;
  }
  
  // Backtrack
  let d = finalD;
  let k = finalKend;
  const runs = [];
  
  while (d > 0) {
    const prevRow = vRows[d - 1];
    const prevKIndex = k - 1;
    const nextKIndex = k + 1;
    
    const canRemove = prevKIndex >= -(d - 1) && prevKIndex <= (d - 1) && prevRow[prevKIndex + (d - 1)] !== -1 && prevRow[prevKIndex + (d - 1)] < n;
    const canAdd = nextKIndex >= -(d - 1) && nextKIndex <= (d - 1) && prevRow[nextKIndex + (d - 1)] !== -1 && (prevRow[nextKIndex + (d - 1)] - 1 - k) < m;
    
    const removeX = canRemove ? prevRow[prevKIndex + (d - 1)] : -1;
    const addX = canAdd ? prevRow[nextKIndex + (d - 1)] : -1;
    
    const byDeletion = canRemove ? removeX + 1 : -2;
    const byInsertion = canAdd ? addX : -2;
    
    let prevK, op, prevX;
    if (byDeletion >= byInsertion) {
      prevK = k - 1;
      op = DELETE;
      prevX = removeX;
    } else {
      prevK = k + 1;
      op = INSERT;
      prevX = addX;
    }
    
    const snakeStartX = (op === DELETE) ? prevX + 1 : prevX;
    const endX = vRows[d][k + d];
    const snakeLen = endX - snakeStartX;
    if (snakeLen > 0) {
      runs.push({ kindNum: 0, kind: KEEP, count: snakeLen });
    }
    runs.push({ kindNum: op === DELETE ? 1 : 2, kind: op, count: 1 });
    
    d--;
    k = prevK;
  }
  
  const finalX = vRows[0][0];
  if (finalX > 0) {
    runs.push({ kindNum: 0, kind: KEEP, count: finalX });
  }
  
  runs.reverse();
  
  const merged = [];
  for (const r of runs) {
    const last = merged[merged.length - 1];
    if (last && last.kind === r.kind) {
      last.count += r.count;
    } else {
      merged.push({ ...r });
    }
  }
  return merged;
}

function written(op, line) {
  return line.endsWith("\n") ? `${op}${line}` : `${op}${line}\n%\n`;
}

export function run(input) {
  if (input === null || typeof input !== "object" || typeof input.old !== "string" || typeof input.new !== "string") {
    throw new TypeError("makefun-diff: the input is { old, new }, two strings");
  }
  const oldText = input.old;
  const newText = input.new;
  
  const { a, b, oldLines: aLines, newLines: bLines } = tokenizeAndIntern(oldText, newText);
  const n = a.length;
  const m = b.length;
  
  let prefix = 0;
  while (prefix < n && prefix < m && a[prefix] === b[prefix]) prefix++;
  let suffix = 0;
  while (suffix < n - prefix && suffix < m - prefix && a[n - 1 - suffix] === b[m - 1 - suffix]) suffix++;
  
  const runs = [];
  if (prefix > 0) runs.push({ kind: KEEP, count: prefix });
  
  const midA = a.subarray(prefix, n - suffix);
  const midB = b.subarray(prefix, m - suffix);
  
  if (midA.length > 0 || midB.length > 0) {
    let midRuns = null;
    if (wasmDiffFn && wasmMemory) {
      try {
        console.log("Entering WASM try block, midA:", midA.length, "midB:", midB.length);
        const aPtr = 0;
        const bPtr = midA.length * 4;
        const outPtr = (midA.length + midB.length) * 4 + 1024;
        const vbase = outPtr + 1024 * 1024;
        
        const viewA = new Int32Array(wasmMemory.buffer, aPtr, midA.length);
        viewA.set(midA);
        const viewB = new Int32Array(wasmMemory.buffer, bPtr, midB.length);
        viewB.set(midB);
        
        console.log("Calling wasmDiffFn...");
        const runCount = wasmDiffFn(aPtr, midA.length, bPtr, midB.length, vbase, outPtr);
        console.log("wasmDiffFn returned runCount:", runCount);
        if (runCount >= 0) {
          const outView = new Int32Array(wasmMemory.buffer, outPtr, runCount * 2);
          midRuns = [];
          for (let i = 0; i < runCount; i++) {
            const kindNum = outView[i * 2];
            const count = outView[i * 2 + 1];
            const kind = kindNum === 0 ? KEEP : (kindNum === 1 ? DELETE : INSERT);
            midRuns.push({ kind, count });
          }
        }
      } catch (e) {
        console.error("WASM invocation failed:", e, e.stack);
        midRuns = null;
      }
    }
    
    if (!midRuns) {
      midRuns = computeMyersRuns(midA, midB).map(r => ({
        kind: r.kindNum === 0 ? KEEP : (r.kindNum === 1 ? DELETE : INSERT),
        count: r.count
      }));
    }
    runs.push(...midRuns);
  }
  if (suffix > 0) runs.push({ kind: KEEP, count: suffix });
  
  const changes = [];
  let o = 0;
  let p = 0;
  let deleted = 0;
  let inserted = 0;
  
  for (const r of runs) {
    if (r.kind === KEEP) {
      o += r.count;
      p += r.count;
      continue;
    }
    let c = changes[changes.length - 1];
    if (!c || c.o + c.dels !== o || c.p + c.ins !== p) {
      c = { o, p, dels: 0, ins: 0 };
      changes.push(c);
    }
    if (r.kind === DELETE) {
      c.dels += r.count;
      o += r.count;
      deleted += r.count;
    } else {
      c.ins += r.count;
      p += r.count;
      inserted += r.count;
    }
  }
  
  const hunks = [];
  for (const c of changes) {
    const h = hunks[hunks.length - 1];
    const prev = h ? h[h.length - 1] : undefined;
    if (prev && c.o - (prev.o + prev.dels) <= 2 * CONTEXT) {
      h.push(c);
    } else {
      hunks.push([c]);
    }
  }
  
  const out = [`${FORMAT} old=${n} new=${m} hunks=${hunks.length} deleted=${deleted} inserted=${inserted}\n`];
  for (const h of hunks) {
    const first = h[0];
    const last = h[h.length - 1];
    const oldStart = Math.max(0, first.o - CONTEXT);
    const newStart = first.p - (first.o - oldStart);
    const after = Math.min(CONTEXT, n - (last.o + last.dels));
    const oldEnd = last.o + last.dels + after;
    const newEnd = last.p + last.ins + after;
    
    out.push(`@ ${oldStart + 1} ${oldEnd - oldStart} ${newStart + 1} ${newEnd - newStart}\n`);
    let at = oldStart;
    for (const c of h) {
      for (; at < c.o; at++) out.push(written(KEEP, aLines[at]));
      for (let i = 0; i < c.dels; i++) out.push(written(DELETE, aLines[c.o + i]));
      for (let i = 0; i < c.ins; i++) out.push(written(INSERT, bLines[c.p + i]));
      at = c.o + c.dels;
    }
    for (; at < oldEnd; at++) out.push(written(KEEP, aLines[at]));
  }
  return out.join("");
}
