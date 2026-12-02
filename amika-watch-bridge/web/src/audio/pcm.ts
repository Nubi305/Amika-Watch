// PCM helpers: base64 <-> 16-bit samples, resampling the microphone to what the Bridge wants, WAV parsing.

export function base64ToBytes(text: string): Uint8Array {
  const binary = atob(text);
  const out = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) out[i] = binary.charCodeAt(i);
  return out;
}

export function bytesToBase64(bytes: Uint8Array): string {
  let binary = "";
  const step = 0x8000;
  for (let i = 0; i < bytes.length; i += step) binary += String.fromCharCode(...bytes.subarray(i, i + step));
  return btoa(binary);
}

/** Little-endian PCM16 bytes, whatever the machine's own byte order. */
export function bytesToInt16(bytes: Uint8Array): Int16Array {
  const count = bytes.length >> 1;
  const out = new Int16Array(count);
  const view = new DataView(bytes.buffer, bytes.byteOffset, count * 2);
  for (let i = 0; i < count; i++) out[i] = view.getInt16(i * 2, true);
  return out;
}

export function base64ToInt16(text: string): Int16Array {
  return bytesToInt16(base64ToBytes(text));
}

export function int16ToBytes(samples: Int16Array): Uint8Array {
  const out = new Uint8Array(samples.length * 2);
  const view = new DataView(out.buffer);
  for (let i = 0; i < samples.length; i++) view.setInt16(i * 2, samples[i]!, true);
  return out;
}

export function floatToInt16(samples: Float32Array): Int16Array {
  const out = new Int16Array(samples.length);
  for (let i = 0; i < samples.length; i++) {
    const v = Math.max(-1, Math.min(1, samples[i]!));
    out[i] = Math.round(v < 0 ? v * 32768 : v * 32767);
  }
  return out;
}

export function int16ToFloat(samples: Int16Array): Float32Array {
  const out = new Float32Array(samples.length);
  for (let i = 0; i < samples.length; i++) out[i] = samples[i]! / 32768;
  return out;
}

/** Mono resampling for speech: a windowed-sinc low-pass at the lower of the two Nyquist rates, then linear
 * interpolation. Plain and dependency-free; the microphone's 44.1 or 48 kHz becomes the 16 kHz the Bridge takes (D-47). */
export function resample(input: Float32Array, fromRate: number, toRate: number): Float32Array {
  if (fromRate === toRate || input.length === 0) return input.slice();
  let source = input;
  if (toRate < fromRate) {
    const cutoff = 0.45 * toRate / fromRate;  // cycles per input sample, a little under the new Nyquist
    const half = Math.min(64, Math.ceil(4 * fromRate / toRate));
    const taps = new Float32Array(2 * half + 1);
    let sum = 0;
    for (let i = -half; i <= half; i++) {
      const sinc = i === 0 ? 2 * cutoff : Math.sin(2 * Math.PI * cutoff * i) / (Math.PI * i);
      const hann = 0.5 + 0.5 * Math.cos(Math.PI * i / (half + 1));
      taps[i + half] = sinc * hann;
      sum += sinc * hann;
    }
    for (let i = 0; i < taps.length; i++) taps[i] = taps[i]! / sum;
    const filtered = new Float32Array(input.length);
    for (let n = 0; n < input.length; n++) {
      let acc = 0;
      const from = Math.max(0, n - half), to = Math.min(input.length - 1, n + half);
      for (let k = from; k <= to; k++) acc += input[k]! * taps[k - n + half]!;
      filtered[n] = acc;
    }
    source = filtered;
  }
  const length = Math.floor(input.length * toRate / fromRate);
  const out = new Float32Array(length);
  const ratio = fromRate / toRate;
  for (let i = 0; i < length; i++) {
    const position = i * ratio;
    const index = Math.floor(position);
    const frac = position - index;
    const a = source[index] ?? 0, b = source[index + 1] ?? a;
    out[i] = a + (b - a) * frac;
  }
  return out;
}

export interface WavAudio { sampleRate: number; samples: Int16Array }

/** A RIFF/WAVE file of 16-bit mono PCM (what POST /hourly/clip returns). Throws on anything else. */
export function parseWav(bytes: Uint8Array): WavAudio {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const tag = (at: number) => String.fromCharCode(bytes[at]!, bytes[at + 1]!, bytes[at + 2]!, bytes[at + 3]!);
  if (bytes.length < 12 || tag(0) !== "RIFF" || tag(8) !== "WAVE") throw new Error("not a WAV file");
  let at = 12, sampleRate = 0, found = false;
  while (at + 8 <= bytes.length) {
    const size = view.getUint32(at + 4, true);
    const body = at + 8;
    if (tag(at) === "fmt ") {
      if (size < 16 || body + 16 > bytes.length) throw new Error("bad fmt chunk");
      const format = view.getUint16(body, true), channels = view.getUint16(body + 2, true), bits = view.getUint16(body + 14, true);
      if (format !== 1 || channels !== 1 || bits !== 16) throw new Error("only 16-bit mono PCM");
      sampleRate = view.getUint32(body + 4, true);
      found = true;
    } else if (tag(at) === "data") {
      if (!found) throw new Error("data before fmt");
      const end = Math.min(bytes.length, body + size);
      return { sampleRate, samples: bytesToInt16(bytes.subarray(body, end)) };
    }
    at = body + size + (size & 1);
  }
  throw new Error("no data chunk");
}

/** Root mean square level in dBFS of float samples (silence: -Infinity). */
export function levelDb(samples: Float32Array): number {
  if (samples.length === 0) return -Infinity;
  let energy = 0;
  for (let i = 0; i < samples.length; i++) energy += samples[i]! * samples[i]!;
  return 20 * Math.log10(Math.sqrt(energy / samples.length));
}
