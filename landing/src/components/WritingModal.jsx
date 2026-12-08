import React, { useEffect, useRef } from 'react'

export function WritingModal({ post, onClose }) {
  const closeRef = useRef(null)

  useEffect(() => {
    if (!post) return
    const previousFocus = document.activeElement
    const previousOverflow = document.body.style.overflow
    document.body.style.overflow = 'hidden'
    closeRef.current?.focus()

    const onKeyDown = (event) => {
      if (event.key === 'Escape') {
        event.preventDefault()
        onClose()
      }
    }
    window.addEventListener('keydown', onKeyDown)
    return () => {
      window.removeEventListener('keydown', onKeyDown)
      document.body.style.overflow = previousOverflow
      if (previousFocus && typeof previousFocus.focus === 'function') {
        previousFocus.focus()
      }
    }
  }, [post, onClose])

  if (!post) return null

  return (
    <div
      className="reader"
      role="dialog"
      aria-modal="true"
      aria-labelledby="reader-title"
      onClick={onClose}
    >
      <article onClick={(event) => event.stopPropagation()}>
        <button
          ref={closeRef}
          type="button"
          className="close"
          onClick={onClose}
        >
          关闭 ×
        </button>
        <p className="post-meta">
          {post.date} <i aria-hidden="true" /> {post.tag}
        </p>
        <h3 id="reader-title">{post.title}</h3>
        {post.body.map((text) => (
          <p key={text}>{text}</p>
        ))}
        <div className="reader-end">TOP5PLAN · 写于安静的夜晚</div>
      </article>
    </div>
  )
}
