// Build the title and page graphics using the screenshots from Hide'n'Seek.
const fs = require('node:fs')
const path = require('node:path')
const game = 'addons/prophunt_original/gamemodes/prop_hunt'
const output = 'build/branding'
const { createCanvas, GlobalFonts, loadImage } = require(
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
  return loadImage(path.join(game, 'backgrounds', '2013-03-31_0000' + number + '.jpg'))
}

function shade(c, w, h, vertical = false) {
  const gradient = vertical
    ? c.createLinearGradient(0, h, 0, h * 0.46)
    : c.createLinearGradient(0, 0, w * 0.64, 0)
  gradient.addColorStop(0, '#080c10cf')
  gradient.addColorStop(0.6, '#0b141d68')
  gradient.addColorStop(1, '#0000')
  c.fillStyle = gradient
  c.fillRect(0, 0, w, h)
}

async function render() {
  fs.mkdirSync(output, { recursive: true })
  const banner = createCanvas(1280, 480).getContext('2d')
  banner.drawImage(await shot(1), 0, 18, 1366, 512, 0, 0, 1280, 480)
  shade(banner, 1280, 480)
  title(banner, 62, 94, 105)
  save(banner, 'readme.png')

  const github = createCanvas(1280, 640).getContext('2d')
  const chase = await shot(3)
  github.drawImage(chase, 0, 14, 1366, 683, 0, 0, 1280, 640)
  shade(github, 1280, 640)
  title(github, 80, 166, 122)
  save(github, 'github.png')

  const workshop = createCanvas(512, 512).getContext('2d')
  workshop.drawImage(await shot(5), 353, 20, 736, 736, 0, 0, 512, 512)
  shade(workshop, 512, 512, true)
  title(workshop, 32, 346, 85)
  save(workshop, 'workshop.jpg')

  // Keep the red lens visible in both the 24px server list and 32px picker.
  const icon = createCanvas(32, 32).getContext('2d')
  icon.beginPath()
  icon.roundRect(0, 0, 32, 32, 4)
  icon.clip()
  icon.drawImage(chase, 938, 23, 225, 225, 0, 0, 32, 32)
  icon.strokeStyle = '#1a202999'
  icon.lineWidth = 2
  icon.stroke()
  save(icon, 'icon24.png')

  const logo = createCanvas(346, 128).getContext('2d')
  title(logo, 10, 8, 73, true)
  save(logo, 'logo.png')
}
render().catch((error) => {
  console.error(error)
  process.exitCode = 1
})
