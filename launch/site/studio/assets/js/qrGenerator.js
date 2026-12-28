// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
/**
 * Local Offline ISO/IEC 18004 QR Code Generator (Byte Mode, Error Correction Level M, Versions 1–10).
 * Zero external APIs, zero online services, zero network calls.
 */

(function (global) {
    'use strict';

    // ISO/IEC 18004 EC Level M block definitions for Versions 1..10:
    // [ecPerBlock, g1Blocks, g1Data, g2Blocks, g2Data, alignCoords, remainderBits]
    const VERSION_SPECS_M = [
        null,
        [10, 1, 16, 0, 0, [], 0],          // V1  (21x21, max 14 bytes)
        [16, 1, 28, 0, 0, [6, 18], 7],     // V2  (25x25, max 26 bytes)
        [26, 1, 44, 0, 0, [6, 22], 7],     // V3  (29x29, max 42 bytes)
        [18, 2, 32, 0, 0, [6, 26], 7],     // V4  (33x33, max 62 bytes)
        [24, 2, 43, 0, 0, [6, 30], 7],     // V5  (37x37, max 84 bytes)
        [16, 4, 27, 0, 0, [6, 34], 7],     // V6  (41x41, max 106 bytes)
        [18, 4, 31, 0, 0, [6, 22, 38], 0], // V7  (45x45, max 122 bytes)
        [22, 2, 38, 2, 39, [6, 24, 42], 0],// V8  (49x49, max 152 bytes)
        [22, 3, 36, 2, 37, [6, 26, 46], 0],// V9  (53x53, max 180 bytes)
        [26, 4, 43, 1, 44, [6, 28, 50], 0],// V10 (57x57, max 213 bytes)
    ];

    // GF(256) exp/log tables using primitive polynomial 0x11D
    const GF_EXP = new Uint8Array(512);
    const GF_LOG = new Uint8Array(256);
    (function initGf() {
        let x = 1;
        for (let i = 0; i < 255; i++) {
            GF_EXP[i] = x;
            GF_LOG[x] = i;
            x <<= 1;
            if (x & 0x100) x ^= 0x11d;
        }
        for (let i = 255; i < 512; i++) {
            GF_EXP[i] = GF_EXP[i - 255];
        }
    })();

    function gfMul(a, b) {
        if (a === 0 || b === 0) return 0;
        return GF_EXP[GF_LOG[a] + GF_LOG[b]];
    }

    function rsGeneratorPoly(degree) {
        let poly = [1];
        for (let i = 0; i < degree; i++) {
            const next = new Array(poly.length + 1).fill(0);
            const factor = GF_EXP[i];
            for (let j = 0; j < poly.length; j++) {
                next[j] ^= poly[j];
                next[j + 1] ^= gfMul(poly[j], factor);
            }
            poly = next;
        }
        return poly;
    }

    function rsComputeRemainder(data, ecCount) {
        const gen = rsGeneratorPoly(ecCount);
        const rem = new Uint8Array(ecCount);
        for (let i = 0; i < data.length; i++) {
            const factor = data[i] ^ rem[0];
            rem.copyWithin(0, 1);
            rem[ecCount - 1] = 0;
            if (factor !== 0) {
                for (let j = 0; j < ecCount; j++) {
                    rem[j] ^= gfMul(gen[j + 1], factor);
                }
            }
        }
        return rem;
    }

    function utf8Bytes(str) {
        if (typeof TextEncoder !== 'undefined') {
            return new TextEncoder().encode(String(str));
        }
        const raw = unescape(encodeURIComponent(String(str)));
        const out = new Uint8Array(raw.length);
        for (let i = 0; i < raw.length; i++) out[i] = raw.charCodeAt(i);
        return out;
    }

    function chooseVersion(byteLen) {
        for (let v = 1; v < VERSION_SPECS_M.length; v++) {
            const [, g1b, g1d, g2b, g2d] = VERSION_SPECS_M[v];
            const totalDataBytes = g1b * g1d + g2b * g2d;
            const ccBits = v >= 10 ? 16 : 8;
            const headerBits = 4 + ccBits;
            const maxBytes = Math.floor((totalDataBytes * 8 - headerBits) / 8);
            if (byteLen <= maxBytes) return v;
        }
        throw new Error('QR payload exceeds supported Version 10-M capacity (213 bytes).');
    }

    function encodeCodewords(bytes, version) {
        const [ecPerBlock, g1b, g1d, g2b, g2d] = VERSION_SPECS_M[version];
        const totalDataBytes = g1b * g1d + g2b * g2d;
        const ccBits = version >= 10 ? 16 : 8;

        const bits = [];
        const pushBits = (val, len) => {
            for (let i = len - 1; i >= 0; i--) bits.push((val >>> i) & 1);
        };

        // Mode indicator: Byte (0100)
        pushBits(0b0100, 4);
        pushBits(bytes.length, ccBits);
        for (let i = 0; i < bytes.length; i++) pushBits(bytes[i], 8);

        // Terminator (up to 4 zero bits)
        const maxBits = totalDataBytes * 8;
        const termLen = Math.min(4, maxBits - bits.length);
        pushBits(0, termLen);

        // Pad to byte boundary
        while (bits.length % 8 !== 0) bits.push(0);

        // Convert to data bytes and append pad bytes 0xEC, 0x11
        const data = new Uint8Array(totalDataBytes);
        for (let i = 0; i < bits.length; i += 8) {
            let b = 0;
            for (let j = 0; j < 8; j++) b = (b << 1) | bits[i + j];
            data[i >> 3] = b;
        }
        const padBytes = [0xec, 0x11];
        for (let i = bits.length >> 3, p = 0; i < totalDataBytes; i++, p++) {
            data[i] = padBytes[p & 1];
        }

        // Split into RS blocks & interleave
        const dataBlocks = [];
        const ecBlocks = [];
        let offset = 0;
        for (let i = 0; i < g1b; i++) {
            const slice = data.slice(offset, offset + g1d);
            dataBlocks.push(slice);
            ecBlocks.push(rsComputeRemainder(slice, ecPerBlock));
            offset += g1d;
        }
        for (let i = 0; i < g2b; i++) {
            const slice = data.slice(offset, offset + g2d);
            dataBlocks.push(slice);
            ecBlocks.push(rsComputeRemainder(slice, ecPerBlock));
            offset += g2d;
        }

        const out = [];
        const maxDataLen = Math.max(g1d, g2d);
        for (let i = 0; i < maxDataLen; i++) {
            for (let b = 0; b < dataBlocks.length; b++) {
                if (i < dataBlocks[b].length) out.push(dataBlocks[b][i]);
            }
        }
        for (let i = 0; i < ecPerBlock; i++) {
            for (let b = 0; b < ecBlocks.length; b++) {
                out.push(ecBlocks[b][i]);
            }
        }
        return out;
    }

    function computeFormatBits(mask) {
        // Error correction level M = 0b00
        const data = (0b00 << 3) | (mask & 7);
        let rem = data << 10;
        for (let i = 14; i >= 10; i--) {
            if ((rem >>> i) & 1) rem ^= 0x537 << (i - 10);
        }
        return ((data << 10) | rem) ^ 0x5412;
    }

    function computeVersionBits(version) {
        let rem = version << 12;
        for (let i = 17; i >= 12; i--) {
            if ((rem >>> i) & 1) rem ^= 0x1f25 << (i - 12);
        }
        return (version << 12) | rem;
    }

    function buildBaseMatrix(version) {
        const size = version * 4 + 17;
        const modules = Array.from({ length: size }, () => new Uint8Array(size));
        const isFunc = Array.from({ length: size }, () => new Uint8Array(size));

        const setFunc = (r, c, dark) => {
            if (r < 0 || c < 0 || r >= size || c >= size) return;
            modules[r][c] = dark ? 1 : 0;
            isFunc[r][c] = 1;
        };

        // Finder patterns + separators
        const placeFinder = (row, col) => {
            for (let dy = -1; dy <= 7; dy++) {
                for (let dx = -1; dx <= 7; dx++) {
                    const rr = row + dy;
                    const cc = col + dx;
                    if (rr < 0 || cc < 0 || rr >= size || cc >= size) continue;
                    const isBorder = dy === -1 || dy === 7 || dx === -1 || dx === 7;
                    const isOuter = dy === 0 || dy === 6 || dx === 0 || dx === 6;
                    const isInner = dy >= 2 && dy <= 4 && dx >= 2 && dx <= 4;
                    setFunc(rr, cc, !isBorder && (isOuter || isInner));
                }
            }
        };
        placeFinder(0, 0);
        placeFinder(0, size - 7);
        placeFinder(size - 7, 0);

        // Alignment patterns
        const coords = VERSION_SPECS_M[version][5];
        for (let i = 0; i < coords.length; i++) {
            for (let j = 0; j < coords.length; j++) {
                const r = coords[i];
                const c = coords[j];
                if (isFunc[r][c]) continue; // Skip corners overlapping finder patterns
                for (let dy = -2; dy <= 2; dy++) {
                    for (let dx = -2; dx <= 2; dx++) {
                        const dist = Math.max(Math.abs(dy), Math.abs(dx));
                        setFunc(r + dy, c + dx, dist !== 1);
                    }
                }
            }
        }

        // Timing patterns
        for (let i = 8; i < size - 8; i++) {
            setFunc(6, i, (i & 1) === 0);
            setFunc(i, 6, (i & 1) === 0);
        }

        // Dark module
        setFunc(size - 8, 8, true);

        // Reserve format info modules
        for (let i = 0; i <= 8; i++) {
            if (i !== 6) {
                setFunc(8, i, false);
                setFunc(i, 8, false);
            }
        }
        for (let i = 0; i < 8; i++) {
            setFunc(8, size - 1 - i, false);
            if (i < 7) setFunc(size - 1 - i, 8, false);
        }

        // Version info (V7+)
        if (version >= 7) {
            const vBits = computeVersionBits(version);
            for (let i = 0; i < 18; i++) {
                const bit = ((vBits >>> i) & 1) === 1;
                const r = Math.floor(i / 3);
                const c = size - 11 + (i % 3);
                setFunc(r, c, bit);
                setFunc(c, r, bit);
            }
        }

        return { size, modules, isFunc };
    }

    function drawFormatBits(modules, size, mask) {
        const fmt = computeFormatBits(mask);
        // Copy 1: around top-left finder (MSB bit 14 at (8,0) -> LSB bit 0 at (0,8))
        for (let i = 0; i <= 5; i++) modules[8][i] = (fmt >>> (14 - i)) & 1;
        modules[8][7] = (fmt >>> 8) & 1;
        modules[8][8] = (fmt >>> 7) & 1;
        modules[7][8] = (fmt >>> 6) & 1;
        for (let i = 0; i <= 5; i++) modules[5 - i][8] = (fmt >>> (5 - i)) & 1;
        // Copy 2: bottom-left (bits 14..8) & top-right (bits 7..0)
        for (let i = 0; i < 7; i++) modules[size - 1 - i][8] = (fmt >>> (14 - i)) & 1;
        for (let i = 0; i < 8; i++) modules[8][size - 8 + i] = (fmt >>> (7 - i)) & 1;
    }

    function maskBit(mask, r, c) {
        switch (mask) {
            case 0: return ((r + c) & 1) === 0;
            case 1: return (r & 1) === 0;
            case 2: return (c % 3) === 0;
            case 3: return ((r + c) % 3) === 0;
            case 4: return ((Math.floor(r / 2) + Math.floor(c / 3)) & 1) === 0;
            case 5: return (((r * c) % 2) + ((r * c) % 3)) === 0;
            case 6: return ((((r * c) % 2) + ((r * c) % 3)) & 1) === 0;
            case 7: return ((((r + c) % 2) + ((r * c) % 3)) & 1) === 0;
            default: return false;
        }
    }

    function computePenalty(modules, size) {
        let penalty = 0;

        // N1: runs of 5+ same-colored modules in rows & cols
        for (let r = 0; r < size; r++) {
            let run = 1;
            for (let c = 1; c < size; c++) {
                if (modules[r][c] === modules[r][c - 1]) {
                    run++;
                } else {
                    if (run >= 5) penalty += 3 + (run - 5);
                    run = 1;
                }
            }
            if (run >= 5) penalty += 3 + (run - 5);
        }
        for (let c = 0; c < size; c++) {
            let run = 1;
            for (let r = 1; r < size; r++) {
                if (modules[r][c] === modules[r - 1][c]) {
                    run++;
                } else {
                    if (run >= 5) penalty += 3 + (run - 5);
                    run = 1;
                }
            }
            if (run >= 5) penalty += 3 + (run - 5);
        }

        // N2: 2x2 blocks of same color
        for (let r = 0; r < size - 1; r++) {
            for (let c = 0; c < size - 1; c++) {
                const v = modules[r][c];
                if (modules[r][c + 1] === v && modules[r + 1][c] === v && modules[r + 1][c + 1] === v) {
                    penalty += 3;
                }
            }
        }

        // N3: finder-like 1:1:3:1:1 patterns with 4-module light quiet on either side
        const checkLine = (arr) => {
            for (let i = 0; i <= size - 11; i++) {
                const pA =
                    arr[i] === 1 && arr[i + 1] === 0 && arr[i + 2] === 1 && arr[i + 3] === 1 && arr[i + 4] === 1 &&
                    arr[i + 5] === 0 && arr[i + 6] === 1 && arr[i + 7] === 0 && arr[i + 8] === 0 && arr[i + 9] === 0 && arr[i + 10] === 0;
                const pB =
                    arr[i] === 0 && arr[i + 1] === 0 && arr[i + 2] === 0 && arr[i + 3] === 0 && arr[i + 4] === 1 &&
                    arr[i + 5] === 0 && arr[i + 6] === 1 && arr[i + 7] === 1 && arr[i + 8] === 1 && arr[i + 9] === 0 && arr[i + 10] === 1;
                if (pA || pB) penalty += 40;
            }
        };
        const colBuf = new Uint8Array(size);
        for (let r = 0; r < size; r++) checkLine(modules[r]);
        for (let c = 0; c < size; c++) {
            for (let r = 0; r < size; r++) colBuf[r] = modules[r][c];
            checkLine(colBuf);
        }

        // N4: dark module balance
        let dark = 0;
        for (let r = 0; r < size; r++) {
            for (let c = 0; c < size; c++) dark += modules[r][c];
        }
        const percent = (dark * 100) / (size * size);
        const steps = Math.floor(Math.abs(percent - 50) / 5);
        penalty += steps * 10;

        return penalty;
    }

    function encodeQrMatrix(text) {
        const bytes = utf8Bytes(text);
        const version = chooseVersion(bytes.length);
        const codewords = encodeCodewords(bytes, version);
        const { size, modules: base, isFunc } = buildBaseMatrix(version);

        // Place data bits (plus remainder bits, which are 0) in zigzag columns
        const totalBits = codewords.length * 8;
        let bitIdx = 0;
        let upward = true;
        for (let right = size - 1; right >= 1; right -= 2) {
            if (right === 6) right = 5;
            for (let step = 0; step < size; step++) {
                const r = upward ? size - 1 - step : step;
                for (let dx = 0; dx < 2; dx++) {
                    const c = right - dx;
                    if (isFunc[r][c]) continue;
                    let dark = 0;
                    if (bitIdx < totalBits) {
                        dark = (codewords[bitIdx >> 3] >>> (7 - (bitIdx & 7))) & 1;
                    }
                    base[r][c] = dark;
                    bitIdx++;
                }
            }
            upward = !upward;
        }

        // Evaluate all 8 masks and choose lowest penalty
        let bestMask = 0;
        let bestPenalty = Infinity;
        let bestModules = null;

        for (let m = 0; m < 8; m++) {
            const candidate = base.map((row) => row.slice());
            for (let r = 0; r < size; r++) {
                for (let c = 0; c < size; c++) {
                    if (!isFunc[r][c] && maskBit(m, r, c)) {
                        candidate[r][c] ^= 1;
                    }
                }
            }
            drawFormatBits(candidate, size, m);
            const pen = computePenalty(candidate, size);
            if (pen < bestPenalty) {
                bestPenalty = pen;
                bestMask = m;
                bestModules = candidate;
            }
        }

        return {
            version,
            size,
            mask: bestMask,
            modules: bestModules,
        };
    }

    function renderQrSvg(text, options = {}) {
        const qr = encodeQrMatrix(text);
        const quiet = Number.isInteger(options.quietZone) ? options.quietZone : 4;
        const sizePx = Number.isFinite(options.size) ? options.size : 200;
        const total = qr.size + quiet * 2;
        const parts = [];
        for (let r = 0; r < qr.size; r++) {
            for (let c = 0; c < qr.size; c++) {
                if (qr.modules[r][c]) {
                    parts.push(`M${c + quiet},${r + quiet}h1v1h-1z`);
                }
            }
        }
        return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${total} ${total}" width="${sizePx}" height="${sizePx}" shape-rendering="crispEdges" role="img" aria-label="UPI QR Code"><rect width="${total}" height="${total}" fill="#ffffff"/><path d="${parts.join('')}" fill="#000000"/></svg>`;
    }

    global.SoundForgeQr = Object.freeze({
        encodeQrMatrix,
        renderQrSvg,
        computeFormatBits,
        computeVersionBits,
    });
})(typeof window !== 'undefined' ? window : globalThis);
