import React, { useEffect, useRef, useState } from 'react'

export function Nav({ pathname }) {
  const [open, setOpen] = useState(false)
  const headerRef = useRef(null)
  const isDownload = pathname.startsWith('/download')
  const links = [
    ['/#work', '功能', false],
    ['/#flow', '工作流', false],
    ['/download/', '下载', isDownload],
    ['/#writing', '文章', false],
  ]

  useEffect(() => {
    if (!open) return
    const onKeyDown = (event) => {
      if (event.key === 'Escape') setOpen(false)
    }
    const onPointerDown = (event) => {
      if (headerRef.current && !headerRef.current.contains(event.target)) {
        setOpen(false)
      }
    }
    window.addEventListener('keydown', onKeyDown)
    document.addEventListener('pointerdown', onPointerDown)
    return () => {
      window.removeEventListener('keydown', onKeyDown)
      document.removeEventListener('pointerdown', onPointerDown)
    }
  }, [open])

  return (
    <header className="nav" ref={headerRef}>
      <a className="brand" href="/" aria-label="Top5Plan 首页">
        <span className="brand-mark" aria-hidden="true">5</span>
        <span>TOP5PLAN<small>decision &amp; focus</small></span>
      </a>
      <nav
        id="primary-nav"
        className={open ? 'links open' : 'links'}
        aria-label="主导航"
      >
        {links.map(([href, label, active]) => (
          <a
            key={href}
            href={href}
            aria-current={active ? 'page' : undefined}
            className={active ? 'active-link' : undefined}
            onClick={() => setOpen(false)}
          >
            {label}
          </a>
        ))}
        <a
          href="https://github.com/DeepSleep7433/Top5Plan"
          target="_blank"
          rel="noreferrer"
        >
          GitHub ↗
        </a>
        <a className="nav-cta" href="/login">管理端登录</a>
      </nav>
      <button
        type="button"
        className="menu"
        onClick={() => setOpen((v) => !v)}
        aria-label={open ? '关闭导航菜单' : '打开导航菜单'}
        aria-expanded={open}
        aria-controls="primary-nav"
      >
        <i aria-hidden="true" /><i aria-hidden="true" />
      </button>
    </header>
  )
}
