// Build the menu and page graphics from the office chase and original screenshots.
const fs = require('node:fs')
const path = require('node:path')
const output = 'build/branding'
const { createCanvas, GlobalFonts, loadImage, Path2D } = require(
  require.resolve('@napi-rs/canvas', { paths: [output] }),
)
if (!process.argv[2]) throw Error('Pass the path to the garrysmod folder')
for (const face of ['Bold', 'Medium']) {
  const file = path.join(process.argv[2], 'resource', 'fonts', 'Roboto-' + face + '.ttf')
  if (!GlobalFonts.registerFromPath(file, face + 'PH')) throw Error('Missing ' + file)
}

function save(c, file) {
  const bytes = file.endsWith('.jpg') ? c.canvas.toBuffer('image/jpeg', 95) : c.canvas.toBuffer('image/png')
  fs.writeFileSync(path.join(output, file), bytes)
}

function title(c, x, y, size, menu = false) {
  c.save()
  c.translate(x, y)
  c.scale(size / 100, size / 100)
  c.font = '100px BoldPH'
  c.fillStyle = '#fff'
  c.shadowColor = '#000b'
  c.shadowBlur = menu ? 3 : 4
  c.shadowOffsetY = 2
  if (menu) {
    c.lineJoin = 'round'
    c.lineWidth = 4
    c.strokeStyle = '#1c242dd8'
    c.strokeText('Prop Hunt', -5, 73)
    c.shadowColor = 'transparent'
  }
  c.fillText('Prop Hunt', -5, 73)
  c.shadowBlur = 0
  c.shadowColor = '#0008'
  c.shadowOffsetY = 1
  c.fillStyle = '#246fa9'
  c.fillRect(1, 108, 203, 46)
  c.shadowColor = '#0004'
  c.font = '33px MediumPH'
  c.fillStyle = 'white'
  c.fillText("Hide'n'Seek", 15, 142)
  c.restore()
}

async function shot(number) {
  return loadImage(path.join('docs/branding/sources', '2013-03-31_0000' + number + '.jpg'))
}

function shade(c, w, h) {
  const gradient = c.createLinearGradient(0, 0, w * 0.64, 0)
  gradient.addColorStop(0, '#080c10cf')
  gradient.addColorStop(0.6, '#0b141d68')
  gradient.addColorStop(1, '#0000')
  c.fillStyle = gradient
  c.fillRect(0, 0, w, h)
}

// Trace the two silhouettes in the approved 1280 x 480 banner. Keeping the
// cutouts separate lets the crate fill the entire 24px server-browser icon.
const elite = new Path2D(`
  M610 76 Q613 66 631 61 Q657 61 660 96 L661 110 L676 124 L696 125
  Q714 101 714 119 L706 128 L745 129 L745 134 L773 138 L772 147 L720 146
  L727 160 L763 163 L762 174 L731 173 L728 187 L713 195 L702 215 L692 215
  L666 198 L664 184 L657 184 L646 201 L639 207 L640 219 L630 233 L656 265
  L676 304 L673 356 L665 388 L682 392 Q698 387 699 399 L677 410 L662 411
  L662 416 L638 419 L632 364 L636 316 L639 305 L599 287 L582 265 L555 330
  L506 368 L498 387 L489 389 L480 380 L485 344 L496 341 L522 306 L537 239
  L552 210 L548 196 L554 165 L546 162 L544 148 L566 117 L572 105 L588 106
  L592 99 L603 97 Z
  M609 164 L623 173 L634 178 L638 176 L635 172 L648 176 L652 166 L646 191
  Q627 188 606 176 L566 168 Z`)
const runner = new Path2D(`
  M867 164 L919 133 L1063 92 L1121 234 Q1132 224 1137 189
  Q1122 184 1132 178 Q1111 137 1134 138 Q1140 130 1148 136
  Q1156 130 1162 136 Q1174 132 1174 149 Q1173 172 1164 177
  Q1176 184 1158 189 Q1152 232 1129 250 L1124 260 L1065 284
  Q1102 303 1127 337 L1136 338 L1150 333 L1155 340 L1144 348 L1153 356
  L1171 353 L1183 356 Q1206 328 1230 348 L1204 376 L1177 393 L1176 397
  L1156 410 L1133 388 L1122 371 L1097 365 L1103 352 Q1070 302 1027 299
  L979 315 L970 311 L942 322 Q932 408 881 350 L859 326 L847 324 L845 345
  Q856 370 840 379 L822 357 L801 314 L836 300 L848 285 L861 309 L867 307
  L900 351 Q914 364 921 324 L884 331 L835 194 L837 190 Q829 198 828 208 Q839 211 834 218 Q847 242 838 257
  L827 258 Q813 263 805 257 Q789 251 807 217 Q799 211 810 207
  Q820 157 867 164 Z`)

function cutout(ctx, art, shape, outline) {
  ctx.save()
  ctx.lineJoin = 'round'
  ctx.lineWidth = outline
  ctx.strokeStyle = '#f5f9ffeb'
  ctx.stroke(shape)
  ctx.clip(shape, 'evenodd')
  ctx.drawImage(art, 0, 0)
  ctx.restore()
}

function menuArt(art) {
  if (art.width !== 1280 || art.height !== 480) throw Error('Check the office chase cutouts against the new banner')
  const logo = createCanvas(506, 128).getContext('2d')
  title(logo, 7, 15, 60, true)
  const cast = createCanvas(232, 120).getContext('2d')
  cast.scale(0.29, 0.29)
  cast.translate(-455, -36)
  cutout(cast, art, elite, 9)
  cutout(cast, art, runner, 9)
  logo.shadowColor = '#070e18ed'
  logo.shadowBlur = 4
  logo.shadowOffsetY = 2
  logo.drawImage(cast.canvas, 272, 2)
  save(logo, 'logo.png')

  // Downsample the outline with the wood texture to preserve the small limbs.
  const icon = createCanvas(128, 128).getContext('2d')
  icon.scale(4, 4)
  icon.beginPath()
  icon.roundRect(0.5, 0.5, 31, 31, 5)
  const blue = icon.createLinearGradient(0, 0, 0, 32)
  blue.addColorStop(0, '#48a5e3')
  blue.addColorStop(1, '#15568a')
  icon.fillStyle = blue
  icon.fill()
  icon.strokeStyle = '#092d4aa6'
  icon.stroke()
  icon.translate(16, 16)
  icon.scale(0.063, 0.074)
  icon.translate(-1013, -251)
  cutout(icon, art, runner, 24)
  const picker = createCanvas(32, 32).getContext('2d')
  picker.imageSmoothingQuality = 'high'
  picker.drawImage(icon.canvas, 0, 0, 32, 32)
  save(picker, 'icon24.png')
}

async function render() {
  fs.mkdirSync(output, { recursive: true })
  // The office chase is a finished in-game render with the title already applied.
  fs.copyFileSync('docs/branding/readme.png', path.join(output, 'readme.png'))

  const github = createCanvas(1280, 640).getContext('2d')
  const chase = await shot(3)
  github.drawImage(chase, 0, 14, 1366, 683, 0, 0, 1280, 640)
  shade(github, 1280, 640)
  title(github, 80, 166, 122)
  save(github, 'github.png')

  // Match the square Workshop preview. Use the right side of the in-game
  // banner so the Hunter and crate stay together, with room for a new title.
  const office = await loadImage('docs/branding/readme.png')
  const workshop = createCanvas(512, 512).getContext('2d')
  workshop.fillStyle = '#101a25'
  workshop.fillRect(0, 0, 512, 512)
  workshop.drawImage(office, 458, 0, 800, 480, 0, 0, 512, 307)
  const fade = workshop.createLinearGradient(0, 235, 0, 307)
  fade.addColorStop(0, '#101a2500')
  fade.addColorStop(1, '#101a25')
  workshop.fillStyle = fade
  workshop.fillRect(0, 235, 512, 72)
  title(workshop, 40, 321, 94)
  save(workshop, 'workshop.jpg')

  menuArt(office)
}
render().catch((error) => {
  console.error(error)
  process.exitCode = 1
})
