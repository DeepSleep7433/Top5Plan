import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const repoRoot = path.resolve(__dirname, '..')

function formatFileSize(absPath, fallback) {
  try {
    const stat = fs.statSync(absPath)
    if (stat.isFile() && stat.size > 0) {
      return `${(stat.size / (1024 * 1024)).toFixed(1)} MB`
    }
  } catch {
    // Release binaries are gitignored; fall back to documented baseline size.
  }
  return fallback
}

function detectRedirectVersion() {
  const redirectsPath = path.join(__dirname, 'public', '_redirects')
  if (!fs.existsSync(redirectsPath)) return null
  const content = fs.readFileSync(redirectsPath, 'utf8')
  const match = content.match(/\/t5\/dl\/([0-9]+\.[0-9]+\.[0-9]+)\//)
  return match ? match[1] : null
}

function loadReleaseMetadata() {
  const versionPath = path.join(repoRoot, 'VERSION')
  const repoVersion = fs.existsSync(versionPath)
    ? fs.readFileSync(versionPath, 'utf8').trim()
    : '1.13.1'

  const redirectVersion = detectRedirectVersion()
  const repoManifestPath = path.join(repoRoot, 'release', repoVersion, 'manifest.json')
  // Only point public download buttons at repoVersion once both its manifest
  // and _redirects target that published HK directory; otherwise stay aligned
  // with the live _redirects version so t5plan.com never serves 404 links.
  const version =
    fs.existsSync(repoManifestPath) &&
    (!redirectVersion || redirectVersion === repoVersion)
      ? repoVersion
      : redirectVersion || repoVersion

  const manifestPath = path.join(repoRoot, 'release', version, 'manifest.json')
  let manifest = {}
  if (fs.existsSync(manifestPath)) {
    manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'))
  }

  const releaseDate = (manifest.release_date || '2026-12-01').replace(/-/g, '.')
  const artifacts = manifest.artifacts || {}
  const winRel = artifacts.windows_exe_installer || `windows/t5-setup-${version}-x64.exe`
  const portableRel = artifacts.windows_portable || 'windows/t5-windows-release-portable.zip'
  const apkRel = artifacts.android_apk || 'android/t5-plan-android-release-test.apk'

  const releaseDir = path.join(repoRoot, 'release', version)
  const windowsSigned = Boolean(
    manifest.signing?.windows_exe_installer &&
      !String(manifest.signing.windows_exe_installer).toLowerCase().includes('unsigned')
  )

  return {
    version,
    releaseDate,
    windowsFile: path.basename(winRel),
    portableFile: path.basename(portableRel),
    apkFile: path.basename(apkRel),
    windowsSize: formatFileSize(path.join(releaseDir, winRel), '13.1 MB'),
    portableSize: formatFileSize(path.join(releaseDir, portableRel), '16.0 MB'),
    apkSize: formatFileSize(path.join(releaseDir, apkRel), '74.5 MB'),
    windowsSigned,
  }
}

function validateRedirectsPlugin(release) {
  return {
    name: 't5-validate-redirects-and-routes',
    buildStart() {
      const redirectsPath = path.join(__dirname, 'public', '_redirects')
      if (!fs.existsSync(redirectsPath)) return
      const content = fs.readFileSync(redirectsPath, 'utf8')
      const expected = `/t5/dl/${release.version}/`
      if (!content.includes(expected)) {
        this.warn(
          `landing/public/_redirects does not reference ${expected}; update redirects before deploying.`
        )
      }
    },
    closeBundle() {
      const distDir = path.join(__dirname, 'dist')
      const indexPath = path.join(distDir, 'index.html')
      if (!fs.existsSync(indexPath)) return
      const html = fs.readFileSync(indexPath, 'utf8')
      const downloadDir = path.join(distDir, 'download')
      fs.mkdirSync(downloadDir, { recursive: true })
      const downloadHtml = html
        .replace(
          /<title>.*?<\/title>/,
          `<title>下载 Top5Plan v${release.version} · Windows 与 Android</title>`
        )
        .replace(
          /<link rel="canonical" href="https:\/\/t5plan\.com\/" \/>/,
          '<link rel="canonical" href="https://t5plan.com/download/" />'
        )
        .replace(
          /<meta property="og:url" content="https:\/\/t5plan\.com\/" \/>/,
          '<meta property="og:url" content="https://t5plan.com/download/" />'
        )
      fs.writeFileSync(path.join(downloadDir, 'index.html'), downloadHtml, 'utf8')
    },
  }
}

const release = loadReleaseMetadata()

export default defineConfig({
  plugins: [react(), validateRedirectsPlugin(release)],
  define: {
    __T5_RELEASE__: JSON.stringify(release),
  },
  build: { outDir: 'dist', assetsDir: 'assets' },
})
