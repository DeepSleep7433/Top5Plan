import React, { useEffect, useState } from 'react'
import { FEATURES, POSTS, RELEASE, STEPS } from '../data/release'
import { WritingModal } from '../components/WritingModal'

function useSafeReveal() {
  useEffect(() => {
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return
    const els = document.querySelectorAll('[data-reveal]')
    const io = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add('is-in')
            io.unobserve(entry.target)
          }
        })
      },
      { threshold: 0.08 }
    )
    els.forEach((el) => {
      const rect = el.getBoundingClientRect()
      if (rect.top < window.innerHeight * 0.92) {
        el.classList.add('is-in')
      } else {
        el.classList.add('will-reveal')
        io.observe(el)
      }
    })
    return () => io.disconnect()
  }, [])
}

function Hero() {
  return (
    <section className="hero" id="top">
      <div className="hero-grid" aria-hidden="true" />
      <div className="orb orb-a" aria-hidden="true" />
      <div className="orb orb-b" aria-hidden="true" />
      <div className="hero-copy">
        <p className="eyebrow">
          <span className="dot" aria-hidden="true" /> 个人决策与待办系统 · v{RELEASE.version}
        </p>
        <h1>
          每天，<br />
          <em>只做五件事。</em>
        </h1>
        <p className="lede">
          Top5Plan 是一个离线优先的个人决策与待办应用。
          快速记录、主动聚焦、集中处理、认真回顾——用更少的噪音，换回更长的注意力。
        </p>
        <div className="hero-actions">
          <a className="btn primary" href="/download/">
            下载 Top5Plan <span aria-hidden="true">↗</span>
          </a>
          <a className="btn quiet" href="#work">
            了解设计原则 <span aria-hidden="true">↓</span>
          </a>
        </div>
        <div className="hero-meta">
          <span><b>Windows + Android</b> / 多端同步</span>
          <span><b>SQLite</b> / 离线优先</span>
          <span><b>AI 复盘</b> / 显式采纳</span>
        </div>
      </div>
      <div className="hero-card">
        <div className="card-top">
          <span className="traffic" aria-hidden="true"><i /><i /><i /></span>
          <span>today.focus</span>
          <span className="live">V{RELEASE.version}</span>
        </div>
        <div className="focus-head">
          <p>{RELEASE.releaseDate.replaceAll('.', ' / ')} · 今日重点</p>
          <strong>今天，只做五件事。</strong>
        </div>
        <ol className="focus-list">
          {[
            '完成个人基础设施安全审计',
            '整理 Top5Plan 发布说明',
            '把备份恢复演练跑通',
            '留出一小时不被打断的阅读',
            '记录今天最重要的一个判断',
          ].map((item, index) => (
            <li key={item} className={index === 0 ? 'done' : index === 3 ? 'active' : ''}>
              <span>{String(index + 1).padStart(2, '0')}</span>
              <p>{item}</p>
              <i aria-hidden="true">{index === 0 ? '✓' : index === 3 ? '●' : ''}</i>
            </li>
          ))}
        </ol>
        <div className="card-foot">
          <span>已保存到本地</span>
          <span className="sync"><i aria-hidden="true" /> 2 秒后同步</span>
        </div>
        <div className="floating-note">
          <span>今日专注</span>
          <b>1h 42m</b>
          <small>把最好的注意力留给最重要的事</small>
        </div>
      </div>
      <div className="scroll-hint" aria-hidden="true"><span /> SCROLL TO EXPLORE</div>
    </section>
  )
}

function Work() {
  return (
    <section className="section work" id="work">
      <div className="section-head" data-reveal>
        <p className="kicker">/ 能力</p>
        <h2>少一点功能，<br />多一点完成。</h2>
        <p className="aside">
          Top5Plan 不试图管理你的一切。它只负责把今天最重要的五件事，安静地放到你面前。
        </p>
      </div>
      <div className="bento">
        <article className="bento-main" data-reveal>
          <div className="bento-copy">
            <p className="kicker">/ 核心循环</p>
            <h3>快速记录<br />集中处理<br />认真回顾</h3>
            <p>
              输入时不要打断自己，处理时只面对一个队列，回顾时关注判断的质量，而不是完成的数量。
            </p>
          </div>
          <div className="mini-flow" aria-hidden="true">
            <span>CAPTURE</span><i /><span>FOCUS</span><i /><span>REVIEW</span>
            <div className="flow-line" />
          </div>
        </article>
        {FEATURES.map(([num, title, text]) => (
          <article className="bento-card" key={num} data-reveal>
            <span className="num">{num}</span>
            <h4>{title}</h4>
            <p>{text}</p>
          </article>
        ))}
      </div>
    </section>
  )
}

function Flow() {
  return (
    <section className="section flow-section" id="flow">
      <div className="section-head" data-reveal>
        <p className="kicker">/ 工作流</p>
        <h2>一天，四个动作。</h2>
        <p className="aside">
          没有复杂配置，也没有需要学习的第二套方法论。打开，记录，选择，然后开始。
        </p>
      </div>
      <div className="flow-grid">
        {STEPS.map(([num, title, text], index) => (
          <article key={num} data-reveal>
            <span>{num}</span>
            <h3>{title}</h3>
            <p>{text}</p>
            {index < STEPS.length - 1 && <i aria-hidden="true">→</i>}
          </article>
        ))}
      </div>
    </section>
  )
}

function DownloadBand() {
  return (
    <section className="download-band" id="download">
      <div data-reveal>
        <p className="kicker">/ 获取 Top5Plan</p>
        <h2>把今天，<br />压缩到五件事。</h2>
        <p>
          Windows 安装包与 Android APK 已提供下载。当前为自签名发布构建，安装前请阅读平台说明并校验 SHA-256。
        </p>
        <a className="btn primary" href="/download/">
          前往下载页面 <span aria-hidden="true">↗</span>
        </a>
      </div>
      <div className="download-preview" data-reveal>
        <span>LATEST RELEASE</span>
        <strong>{RELEASE.version}</strong>
        <p>{RELEASE.releaseDate}</p>
        <div><i aria-hidden="true" /> Windows x64</div>
        <div><i aria-hidden="true" /> Android 8.0+</div>
        <small>Offline-first · SQLite · Multi-device sync</small>
      </div>
    </section>
  )
}

function Writing() {
  const [active, setActive] = useState(null)
  return (
    <section className="section writing" id="writing">
      <div className="section-head" data-reveal>
        <p className="kicker">/ 日志</p>
        <h2>关于系统的笔记。</h2>
        <p className="aside">
          设计决策、同步架构与个人工作流。文章不会很多，但会尽量诚实。
        </p>
      </div>
      <div className="posts">
        {POSTS.map((post, index) => (
          <button
            type="button"
            className="post"
            key={post.title}
            onClick={() => setActive(post)}
            data-reveal
          >
            <span className="post-index">{String(index + 1).padStart(2, '0')}</span>
            <span className="post-meta">
              {post.date} <i aria-hidden="true" /> {post.tag}
            </span>
            <strong>{post.title}</strong>
            <span className="post-excerpt">{post.excerpt}</span>
            <span className="post-arrow" aria-hidden="true">↗</span>
          </button>
        ))}
      </div>
      <WritingModal post={active} onClose={() => setActive(null)} />
    </section>
  )
}

function About() {
  return (
    <section className="section about" id="about">
      <div className="about-copy" data-reveal>
        <p className="kicker">/ 关于</p>
        <h2>一个应用，<br />一套长期维护的系统。</h2>
        <p>Top5Plan 起源于一个很简单的想法：工具应该帮助人做减法，而不是制造更多待办。</p>
        <p>它离线优先、可恢复、低噪音。Windows 与 Android 共用同一套本地数据模型，服务端负责同步、AI 与版本公告。</p>
      </div>
      <div className="about-panel" data-reveal>
        <div className="about-row"><span>版本</span><b>{RELEASE.version} / {RELEASE.releaseDate}</b></div>
        <div className="about-row"><span>平台</span><b>Windows · Android</b></div>
        <div className="about-row"><span>架构</span><b>Flutter + Go + MySQL</b></div>
        <div className="about-row"><span>原则</span><b>离线优先 · 可恢复 · 低噪音</b></div>
        <div className="seal" aria-hidden="true">
          <span>BUILT FOR</span>
          <strong>FOCUS</strong>
          <i>2026</i>
        </div>
      </div>
    </section>
  )
}

export function HomePage() {
  useSafeReveal()
  return (
    <main>
      <Hero />
      <Work />
      <Flow />
      <DownloadBand />
      <Writing />
      <About />
    </main>
  )
}
