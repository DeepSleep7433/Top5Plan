import React from 'react'

export function Footer() {
  return (
    <footer id="contact">
      <div className="footer-mark" aria-hidden="true">TOP5PLAN</div>
      <div className="footer-row">
        <p>每天，只做五件事。</p>
        <div>
          <a href="/download/">下载</a>
          <a
            href="https://github.com/DeepSleep7433/Top5Plan"
            target="_blank"
            rel="noreferrer"
          >
            GitHub
          </a>
          <a href="/login">管理端登录</a>
          <a
            href="https://github.com/DeepSleep7433/Top5Plan/issues"
            target="_blank"
            rel="noreferrer"
          >
            反馈
          </a>
          <a href="/security-policy.html">安全策略</a>
          <span>© 2026 Top5Plan</span>
        </div>
      </div>
    </footer>
  )
}
