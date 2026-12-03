import { useEffect, useRef } from 'react'

type Props = {
  title: string
  message?: string
  okLabel: string
  cancelLabel?: string
  danger?: boolean
  busy?: boolean
  onOk: () => void
  onCancel: () => void
}

// 確認ダイアログ（プロトタイプの dialog）
export function ConfirmDialog({ title, message, okLabel, cancelLabel = '戻る', danger, busy, onOk, onCancel }: Props) {
  const cancelRef = useRef<HTMLButtonElement>(null)

  useEffect(() => {
    cancelRef.current?.focus()
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onCancel()
    }
    window.addEventListener('keydown', onKeyDown)
    return () => window.removeEventListener('keydown', onKeyDown)
  }, [onCancel])

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-[rgba(15,23,42,.45)] p-5"
      role="dialog"
      aria-modal="true"
      aria-labelledby="dialog-title"
      onClick={(e) => {
        if (e.target === e.currentTarget) onCancel()
      }}
    >
      <div className="w-full max-w-[340px] rounded-2xl bg-white p-[18px]">
        <h3 id="dialog-title" className="m-0 mb-2.5 text-[17px] font-bold">
          {title}
        </h3>
        <p className="m-0 mb-4 text-sm text-muted">{message}</p>
        <div className="flex gap-2">
          <button ref={cancelRef} type="button" className="btn btn-ghost" onClick={onCancel}>
            {cancelLabel}
          </button>
          <button type="button" className={`btn${danger ? ' bg-danger' : ''}`} onClick={onOk} disabled={busy}>
            {okLabel}
          </button>
        </div>
      </div>
    </div>
  )
}
