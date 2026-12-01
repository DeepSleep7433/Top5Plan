import React, { useEffect, useRef, useState } from 'react'
import { createRoot } from 'react-dom/client'
import './styles.css'

const features = [
  ['01', '离线优先', '所有记录先写入本地 SQLite，没有网络也能照常使用。同步在后台安静发生，失败可恢复。'],
  ['02', '每天五件事', '主动选择今天最重要的五项重点。候选池不会制造红点焦虑，只在你需要时出现。'],
  ['03', '多端同步', 'Windows 与 Android 共用同一套数据模型，操作幂等、版本检查、冲突保留。'],
  ['04', 'AI 复盘', '服务端 AI 助手生成日报、周报与提问建议；密钥加密保存，结果显式采纳。'],
]

const steps = [
  ['01', '快速记录', '随手写下想法，不打断当前工作。'],
  ['02', '聚焦五件', '从候选池里主动选择今天真正重要的五件事。'],
  ['03', '集中处理', '固定时间处理任务，而不是被通知牵着走。'],
  ['04', '认真回顾', '记录关键判断，回看 AI 参与方式与结果。'],
]

const downloads = [
  {
    name: 'Windows 安装包',
    file: 't5-setup-1.11.0-x64.exe',
    url: '/downloads/t5-setup-1.11.0-x64.exe',
    meta: 'Windows 10 1809+ · x64 · 12.8 MB',
    note: '推荐。免管理员权限，含 app-local VC++ 运行库。测试构建未签名，SmartScreen 可能提示未知发布者。',
    primary: true,
  },
  {
    name: 'Android APK',
    file: 't5-plan-android-release-test.apk',
    url: '/downloads/t5-plan-android-release-test.apk',
    meta: 'Android 8.0+ · arm64 / armv7 / x86_64 · 72.9 MB',
    note: '测试签名包。安装前需允许“安装未知应用”，不会静默安装。下载后请用 SHA-256 校验文件。',
  },
  {
    name: 'Windows 便携版',
    file: 't5-windows-release-portable.zip',
    url: '/downloads/t5-windows-release-portable.zip',
    meta: 'Windows x64 · ZIP · 15.6 MB',
    note: '解压后直接运行，不写开始菜单、不创建卸载器。',
  },

]

const posts = [
  {
    date: '2026.11.30',
    tag: '设计',
    title: '为什么是五件事，而不是无限清单',
    excerpt: '限制不是束缚，而是把注意力从“还能做什么”拉回“什么最重要”。',
    body: [
      '待办清单最大的问题不是不够长，而是太长。长度会制造一种虚假的安全感：好像写下来就等于做完了。',
      '把今天压缩到五件事，会强迫你面对取舍。取舍带来的不是焦虑，而是清晰。',
      '剩下的任务不是消失，它们只是被放在正确的位置：以后。',
    ],
  },
  {
    date: '2026.10.28',
    tag: '架构',
    title: '本地优先同步系统的边界',
    excerpt: '断网也能记录，恢复后自动合并。同步不应该是使用应用的前提。',
    body: [
      'T5 的第一原则是本地优先：所有输入先落到本地 SQLite，网络只是同步通道。',
      '每次操作都有操作 ID、基础版本和服务端单调 change_seq。重复提交幂等，冲突会保留而不是静默覆盖。',
      '系统允许出错，但必须能够回来。',
    ],
  },
  {
    date: '2026.09.12',
    tag: '方法',
    title: '把判断留下来，而不只是留下完成记录',
    excerpt: '真正值得复盘的不是做了多少，而是为什么这样选择。',
    body: [
      '任务完成后很快就失去意义。真正有长期价值的是当时的判断、犹豫和取舍。',
      'T5 的每日复盘保留三个决策位和一个未解问题，并记录 AI 参与方式与后续回看。',
      '这让人不仅知道做了什么，也知道自己是如何做决定的。',
    ],
  },
]

function useReveal() {
  useEffect(() => {
    const els = document.querySelectorAll('[data-reveal]')
    const io = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          entry.target.classList.add('is-in')
          io.unobserve(entry.target)
        }
      })
    }, { threshold: 0.12 })
    els.forEach((el) => io.observe(el))
    return () => io.disconnect()
  }, [])
}

function CursorGlow() {
  const ref = useRef(null)
  useEffect(() => {
    const move = (event) => {
      if (!ref.current) return
      ref.current.style.setProperty('--x', event.clientX + 'px')
      ref.current.style.setProperty('--y', event.clientY + 'px')
    }
    window.addEventListener('pointermove', move, { passive: true })
    return () => window.removeEventListener('pointermove', move)
  }, [])
  return <div ref={ref} className="cursor-glow" aria-hidden="true" />
}

function Nav() {
  const [open, setOpen] = useState(false)
  const links = [
    ['/#work', '功能'],
    ['/#flow', '工作流'],
    ['/download/', '下载'],
    ['/#writing', '文章'],
  ]
  return (
    <header className="nav">
      <a className="brand" href="/" aria-label="Top5Plan 首页">
        <span className="brand-mark">5</span>
        <span>TOP5PLAN<small>decision & focus</small></span>
      </a>
      <nav className={open ? 'links open' : 'links'} aria-label="主导航">
        {links.map(([href, label]) => (
          <a key={href} href={href} onClick={() => setOpen(false)}>{label}</a>
        ))}
        <a href="https://github.com/DeepSleep7433/Top5Plan" target="_blank" rel="noreferrer">GitHub ↗</a>
        <a className="nav-cta" href="/login">管理端登录</a>
      </nav>
      <button className="menu" onClick={() => setOpen(!open)} aria-label="打开菜单">
        <i /><i />
      </button>
    </header>
  )
}

function Hero() {
  return (
    <section className="hero" id="top">
      <div className="hero-grid" aria-hidden="true" />
      <div className="orb orb-a" aria-hidden="true" />
      <div className="orb orb-b" aria-hidden="true" />
      <div className="hero-copy">
        <p className="eyebrow"><span className="dot" /> 个人决策与待办系统 · v1.11.0</p>
        <h1>
          每天，<br />
          <em>只做五件事。</em>
        </h1>
        <p className="lede">
          Top5Plan 是一个离线优先的个人决策与待办应用。
          快速记录、主动聚焦、集中处理、认真回顾——用更少的噪音，换回更长的注意力。
        </p>
        <div className="hero-actions">
          <a className="btn primary" href="/download/">下载 Top5Plan <span>↗</span></a>
          <a className="btn quiet" href="#work">了解设计原则 <span>↓</span></a>
        </div>
        <div className="hero-meta">
          <span><b>Windows + Android</b> / 多端同步</span>
          <span><b>SQLite</b> / 离线优先</span>
          <span><b>AI 复盘</b> / 显式采纳</span>
        </div>
      </div>
      <div className="hero-card" data-reveal>
        <div className="card-top">
          <span className="traffic"><i /><i /><i /></span>
          <span>today.focus</span>
          <span className="live">V1.11.0</span>
        </div>
        <div className="focus-head">
          <p>2026 / 11 / 16 · 周日</p>
          <strong>今天，只做五件事。</strong>
        </div>
        <ol className="focus-list">
          {['完成个人基础设施安全审计', '整理 Top5Plan 发布说明', '把备份恢复演练跑通', '留出一小时不被打断的阅读', '记录今天最重要的一个判断'].map((item, index) => (
            <li key={item} className={index === 0 ? 'done' : index === 3 ? 'active' : ''}>
              <span>{String(index + 1).padStart(2, '0')}</span>
              <p>{item}</p>
              <i>{index === 0 ? '✓' : index === 3 ? '●' : ''}</i>
            </li>
          ))}
        </ol>
        <div className="card-foot">
          <span>已保存到本地</span>
          <span className="sync"><i /> 2 秒后同步</span>
        </div>
        <div className="floating-note">
          <span>今日剩余</span>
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
        <p className="aside">Top5Plan 不试图管理你的一切。它只负责把今天最重要的五件事，安静地放到你面前。</p>
      </div>
      <div className="bento">
        <article className="bento-main" data-reveal>
          <div className="bento-copy">
            <p className="kicker">/ 核心循环</p>
            <h3>快速记录<br />集中处理<br />认真回顾</h3>
            <p>输入时不要打断自己，处理时只面对一个队列，回顾时关注判断的质量，而不是完成的数量。</p>
          </div>
          <div className="mini-flow" aria-hidden="true">
            <span>CAPTURE</span><i /><span>FOCUS</span><i /><span>REVIEW</span>
            <div className="flow-line" />
          </div>
        </article>
        {features.map(([num, title, text]) => (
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
        <p className="aside">没有复杂配置，也没有需要学习的第二套方法论。打开，记录，选择，然后开始。</p>
      </div>
      <div className="flow-grid">
        {steps.map(([num, title, text], index) => (
          <article key={num} data-reveal>
            <span>{num}</span>
            <h3>{title}</h3>
            <p>{text}</p>
            {index < steps.length - 1 && <i aria-hidden="true">→</i>}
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
        <p>Windows 安装包与 Android APK 已提供下载。当前为测试构建，正式发布前请阅读版本说明。</p>
        <a className="btn primary" href="/download/">前往下载页面 <span>↗</span></a>
      </div>
      <div className="download-preview" data-reveal>
        <span>LATEST RELEASE</span>
        <strong>1.11.0</strong>
        <p>2026.11.30</p>
        <div><i /> Windows x64</div>
        <div><i /> Android 8.0+</div>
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
        <p className="aside">设计决策、同步架构与个人工作流。文章不会很多，但会尽量诚实。</p>
      </div>
      <div className="posts">
        {posts.map((post, index) => (
          <button className="post" key={post.title} onClick={() => setActive(post)} data-reveal>
            <span className="post-index">{String(index + 1).padStart(2, '0')}</span>
            <span className="post-meta">{post.date} <i /> {post.tag}</span>
            <strong>{post.title}</strong>
            <span className="post-excerpt">{post.excerpt}</span>
            <span className="post-arrow">↗</span>
          </button>
        ))}
      </div>
      {active && (
        <div className="reader" role="dialog" aria-modal="true" onClick={() => setActive(null)}>
          <article onClick={(event) => event.stopPropagation()}>
            <button className="close" onClick={() => setActive(null)}>关闭 ×</button>
            <p className="post-meta">{active.date} <i /> {active.tag}</p>
            <h3>{active.title}</h3>
            {active.body.map((text) => <p key={text}>{text}</p>)}
            <div className="reader-end">TOP5PLAN · 写于安静的夜晚</div>
          </article>
        </div>
      )}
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
        <div className="about-row"><span>版本</span><b>1.11.0 / 2026.11.30</b></div>
        <div className="about-row"><span>平台</span><b>Windows · Android</b></div>
        <div className="about-row"><span>架构</span><b>Flutter + Go + MySQL</b></div>
        <div className="about-row"><span>原则</span><b>离线优先 · 可恢复 · 低噪音</b></div>
        <div className="seal">
          <span>BUILT FOR</span>
          <strong>FOCUS</strong>
          <i>2026</i>
        </div>
      </div>
    </section>
  )
}

function Footer() {
  return (
    <footer id="contact">
      <div className="footer-mark" data-reveal>TOP5PLAN</div>
      <div className="footer-row">
        <p>每天，只做五件事。</p>
        <div>
          <a href="/download/">下载</a>
          <a href="https://github.com/DeepSleep7433/Top5Plan" target="_blank" rel="noreferrer">GitHub</a>
          <a href="/login">管理端登录</a>
          <a href="https://github.com/DeepSleep7433/Top5Plan/issues" target="_blank" rel="noreferrer">反馈</a>
          <span>© 2026 Top5Plan</span>
        </div>
      </div>
    </footer>
  )
}

function DownloadPage() {
  useReveal()
  return (
    <main className="download-page">
      <section className="download-hero">
        <div className="download-hero-copy" data-reveal>
          <p className="eyebrow"><span className="dot" /> TOP5PLAN / RELEASE 1.11.0</p>
          <h1>下载。<br /><em>然后开始。</em></h1>
          <p className="lede">选择你的平台。当前为测试构建，未使用正式商业代码签名；安装前请确认你理解对应说明。</p>
          <div className="download-meta">
            <span>2026.11.30</span>
            <span>Windows + Android</span>
            <span>离线优先</span>
          </div>
        </div>
        <div className="download-hero-card" data-reveal>
          <span>LATEST</span>
          <strong>v1.11.0</strong>
          <p>production sync & updates</p>
          <div><i /> Windows x64</div>
          <div><i /> Android APK</div>
          <div><i /> Server included</div>
        </div>
      </section>

      <section className="release-strip">
        <div data-reveal>
          <p className="kicker">/ RELEASE 1.11.0</p>
          <h2>Windows 与 Android，<br />同步与更新正式可用。</h2>
          <p>Release 1.11.0 提供 Windows 安装包与 Android APK。Windows 为 per-user 安装，不需要管理员权限；Android 为测试签名包，安装前需允许“安装未知应用”。下载会通过 HTTPS 安全跳转到发布文件。</p>
          <div className="release-actions">
            <a className="btn primary" href="/downloads/t5-setup-1.11.0-x64.exe" download>Windows 安装包 <span>↓</span></a>
            <a className="btn quiet" href="/downloads/t5-plan-android-release-test.apk" download>Android APK <span>↓</span></a>
          </div>
        </div>
        <ul data-reveal>
          <li><span>01</span><b>离线优先</b><small>SQLite 本地保存，断网也能记录</small></li>
          <li><span>02</span><b>多端同步</b><small>幂等操作、版本检查、冲突保留</small></li>
          <li><span>03</span><b>五件事</b><small>每天只选择最重要的五项重点</small></li>
          <li><span>04</span><b>AI 复盘</b><small>日报、周报与显式采纳建议</small></li>
        </ul>
      </section>

      <section className="download-list-section">
        <div className="section-head" data-reveal>
          <p className="kicker">/ 下载</p>
          <h2>选择你的平台。</h2>
          <p className="aside">页面与下载入口均由 t5plan.com 提供；安装包会跳转到发布文件，校验文件见页面底部。</p>
        </div>
        <div className="download-list">
          {downloads.map((item) => (
            <article className={`download-card${item.primary ? ' primary' : ''}${item.disabled ? ' disabled' : ''}`} key={item.name} data-reveal>
              <div>
                <span className="download-tag">{item.disabled ? 'NOT AVAILABLE' : item.primary ? 'RECOMMENDED' : item.meta.split('·')[0]}</span>
                <h3>{item.name}</h3>
                <p>{item.note}</p>
                <small>{item.meta}</small>
              </div>
              {item.disabled ? (
                <span className="download-button disabled">暂未开放</span>
              ) : (
                <a className="download-button" href={item.url} download>
                  下载 <span>↓</span>
                </a>
              )}
            </article>
          ))}
        </div>
        <div className="checksum" data-reveal>
          <p>SHA-256 校验文件</p>
          <a href="/downloads/SHA256SUMS.txt" download>下载 SHA256SUMS.txt ↗</a>
          <span>如果下载文件损坏，请重新下载并校验 SHA-256。</span>
        </div>
      </section>
      <Footer />
    </main>
  )
}

function HomePage() {
  useReveal()
  return (
    <>
      <Nav />
      <main>
        <Hero />
        <Work />
        <Flow />
        <DownloadBand />
        <Writing />
        <About />
      </main>
      <Footer />
    </>
  )
}

function App() {
  const path = window.location.pathname
  if (path.startsWith('/download')) {
    return <><Nav /><DownloadPage /></>
  }
  return <HomePage />
}

createRoot(document.getElementById('root')).render(<App />)
