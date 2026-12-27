// Makes a picture fit for the web, in two sizes, without its hidden data.
import fs from 'node:fs'; import path from 'node:path'; import sharp from 'sharp';
export const BIG = 1920; const SMALL = 640;
export async function picture(buf, to, id) {
  fs.mkdirSync(to, { recursive: true });       // sharp leaves out all metadata unless asked to keep it
  const img = sharp(buf, { limitInputPixels: false }).rotate(), big = await img.clone().resize(BIG, BIG, { fit: 'inside', withoutEnlargement: true }).webp({ quality: 82 }).toFile(path.join(to, id + '.webp')); await img.clone().resize(SMALL, SMALL, { fit: 'inside', withoutEnlargement: true }).webp({ quality: 80 }).toFile(path.join(to, id + '-small.webp')); return { width: big.width, height: big.height };
}
