import { useEffect } from 'react'

type Props = {
  message: string | null
  onDone: () => void
}

const SHOW_MS = 1800

// 画面の下に短く出るメッセージ（プロトタイプの toast）。1.8秒で消える
export function Toast({ message, onDone }: Props) {
  useEffect(() => {
    if (!message) return
    const timer = window.setTimeout(onDone, SHOW_MS)
    return () => window.clearTimeout(timer)
  }, [message, onDone])

  if (!message) return null
  return (
    <div className="toast" role="status">
      {message}
    </div>
  )
}
