import sharp from "sharp";
import { readFileSync } from "node:fs";
import { resolve, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const svg = readFileSync(resolve(here, "icon.svg"));
const outDir = resolve(here, "..", "Resources", "Assets.xcassets", "AppIcon.appiconset");

const sizes = [20, 29, 40, 58, 76, 80, 152, 167, 1024];
for (const size of sizes) {
  await sharp(svg, { density: 384 })
    .resize(size, size, { kernel: "lanczos3" })
    .png({ compressionLevel: 9 })
    .toFile(resolve(outDir, `Icon-${size}.png`));
  console.log(`wrote Icon-${size}.png`);
}

// The 20pt @2x slot and the 40pt @1x slot share the same pixel size but
// use distinct filenames for maximum asset-catalog compatibility.
await sharp(svg, { density: 384 })
  .resize(40, 40, { kernel: "lanczos3" })
  .png({ compressionLevel: 9 })
  .toFile(resolve(outDir, "Icon-20@2x.png"));
console.log("wrote Icon-20@2x.png");
