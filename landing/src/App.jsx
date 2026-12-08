import React, { useEffect, useState } from 'react'
import { RELEASE } from './data/release'
import { Nav } from './components/Nav'
import { Footer } from './components/Footer'
import { HomePage } from './pages/HomePage'
import { DownloadPage } from './pages/DownloadPage'

export function App({ initialPath }) {
  const [pathname, setPathname] = useState(
    () => initialPath ?? (typeof window !== 'undefined' ? window.location.pathname : '/')
  )
  const isDownload = pathname.startsWith('/download')

  useEffect(() => {
    const onPopState = () => setPathname(window.location.pathname)
    window.addEventListener('popstate', onPopState)
    return () => window.removeEventListener('popstate', onPopState)
  }, [])

  useEffect(() => {
    document.title = isDownload
      ? `下载 Top5Plan v${RELEASE.version} · Windows 与 Android`
      : 'Top5Plan · 每天只做五件事'
  }, [isDownload])

  return (
    <>
      <Nav pathname={pathname} />
      {isDownload ? <DownloadPage /> : <HomePage />}
      <Footer />
    </>
  )
}
