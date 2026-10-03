#!/usr/bin/env bun
const [basePath, overlayPath, outputPath] = Bun.argv.slice(2);
if (!basePath || !overlayPath || !outputPath) {
  throw new Error("Usage: merge-jsonc <base> <overlay> <output>");
}

function isObject(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

function merge(base: unknown, overlay: unknown): unknown {
  if (!isObject(base) || !isObject(overlay)) return overlay;
  const result = { ...base };
  for (const [key, value] of Object.entries(overlay)) {
    Object.defineProperty(result, key, {
      value: Object.hasOwn(result, key) ? merge(result[key], value) : value,
      enumerable: true,
      configurable: true,
      writable: true,
    });
  }
  return result;
}

const base = Bun.JSONC.parse(await Bun.file(basePath).text());
if (!isObject(base)) throw new Error("Zed base settings must be an object");
let result = base;
if (await Bun.file(overlayPath).exists()) {
  const overlay = Bun.JSONC.parse(await Bun.file(overlayPath).text());
  if (!isObject(overlay)) throw new Error("Zed local settings must be an object");
  result = merge(base, overlay) as Record<string, unknown>;
}
await Bun.write(outputPath, `${JSON.stringify(result, null, 2)}\n`);
