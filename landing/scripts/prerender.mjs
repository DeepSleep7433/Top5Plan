import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const landingDir = path.resolve(__dirname, '..')
const distDir = path.join(landingDir, 'dist')
const ssrDir = path.join(landingDir, '.ssr-tmp')
const entryFile = path.join(ssrDir, 'entry-server.js')

try {
  const { render } = await import(pathToFileURL(entryFile).href)
  const routes = [
    { pathname: '/', htmlFile: path.join(distDir, 'index.html') },
    { pathname: '/download/', htmlFile: path.join(distDir, 'download', 'index.html') },
  ]
  for (const { pathname, htmlFile } of routes) {
    if (!fs.existsSync(htmlFile)) continue
    const template = fs.readFileSync(htmlFile, 'utf8')
    const rendered = render(pathname)
    const out = template.replace('<div id="root"></div>', `<div id="root">${rendered}</div>`)
    fs.writeFileSync(htmlFile, out, 'utf8')
  }
  console.log('Prerendered static HTML for / and /download/')
} finally {
  fs.rmSync(ssrDir, { recursive: true, force: true })
}
