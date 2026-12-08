import React from 'react'
import { DOWNLOADS, RELEASE } from '../data/release'

export function DownloadPage() {
  return (
    <main className="download-page">
      <section className="download-hero">
        <div className="download-hero-copy">
          <p className="eyebrow">
            <span className="dot" aria-hidden="true" /> TOP5PLAN / RELEASE {RELEASE.version}
          </p>
          <h1>下载。<br /><em>然后开始。</em></h1>
          <p className="lede">
            选择你的平台。当前为独立自签名构建，未使用商业代码签名证书；安装前请确认你理解对应说明并校验 SHA-256。
          </p>
          <div className="download-meta">
            <span>{RELEASE.releaseDate}</span>
            <span>Windows + Android</span>
            <span>离线优先</span>
          </div>
        </div>
        <div className="download-hero-card">
          <span>LATEST</span>
          <strong>v{RELEASE.version}</strong>
          <p>production sync &amp; updates</p>
          <div><i aria-hidden="true" /> Windows x64</div>
          <div><i aria-hidden="true" /> Android APK</div>
          <div><i aria-hidden="true" /> SHA-256 verified</div>
        </div>
      </section>

      <section className="release-strip">
        <div>
          <p className="kicker">/ RELEASE {RELEASE.version}</p>
          <h2>Windows 与 Android，<br />同步与更新正式可用。</h2>
          <p>
            Release {RELEASE.version} 提供 Windows 安装包与 Android APK。Windows 为 per-user 安装，不需要管理员权限；Android 为自签名发布包，安装前需允许“安装未知应用”。下载会通过 HTTPS 安全跳转到发布文件。
          </p>
          <div className="release-actions">
            <a
              className="btn primary"
              href={`/downloads/${RELEASE.windowsFile}`}
              download
            >
              Windows 安装包 <span aria-hidden="true">↓</span>
            </a>
            <a
              className="btn quiet"
              href={`/downloads/${RELEASE.apkFile}`}
              download
            >
              Android APK <span aria-hidden="true">↓</span>
            </a>
          </div>
        </div>
        <ul>
          <li><span>01</span><b>离线优先</b><small>SQLite 本地保存，断网也能记录</small></li>
          <li><span>02</span><b>多端同步</b><small>幂等操作、版本检查、冲突保留</small></li>
          <li><span>03</span><b>五件事</b><small>每天只选择最重要的五项重点</small></li>
          <li><span>04</span><b>AI 复盘</b><small>日报、周报与显式采纳建议</small></li>
        </ul>
      </section>

      <section className="download-list-section">
        <div className="section-head">
          <p className="kicker">/ 下载</p>
          <h2>选择你的平台。</h2>
          <p className="aside">
            页面与下载入口均由 t5plan.com 提供；安装包会跳转到发布文件，校验文件见页面底部。
          </p>
        </div>
        <div className="download-list">
          {DOWNLOADS.map((item) => (
            <article
              className={`download-card${item.primary ? ' primary' : ''}`}
              key={item.name}
            >
              <div>
                <span className="download-tag">
                  {item.primary ? 'RECOMMENDED' : item.meta.split('·')[0].trim()}
                </span>
                <h3>{item.name}</h3>
                <p>{item.note}</p>
                <small>{item.meta}</small>
              </div>
              <a className="download-button" href={item.url} download>
                下载 <span aria-hidden="true">↓</span>
              </a>
            </article>
          ))}
        </div>
        <div className="checksum">
          <p>SHA-256 校验文件</p>
          <a href="/downloads/SHA256SUMS.txt" download>
            下载 SHA256SUMS.txt ↗
          </a>
          <span>如果下载文件损坏，请重新下载并校验 SHA-256。</span>
        </div>
      </section>
    </main>
  )
}
