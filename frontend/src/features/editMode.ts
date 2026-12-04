import { useEffect, useState } from 'react'
import { useBlocker } from 'react-router'

// 編集モードの状態（要件5-7）。変更は保存するまで画面の中だけで持ち、API には送らない（設計7-4）
export function useEditMode() {
  const [editing, setEditing] = useState(false)
  // 器具ID → 変更後の習得状況。元の状態に戻したものは消す
  const [changes, setChanges] = useState<Map<number, boolean>>(new Map())
  const dirty = editing && changes.size > 0

  const toggle = (id: number, saved: boolean) =>
    setChanges((prev) => {
      const next = new Map(prev)
      const shown = prev.has(id) ? prev.get(id)! : saved
      if (!shown === saved) next.delete(id)
      else next.set(id, !shown)
      return next
    })

  const start = () => {
    setChanges(new Map())
    setEditing(true)
  }
  const finish = () => {
    setEditing(false)
    setChanges(new Map())
  }

  // 保存していない変更があるまま、ほかの画面へ移ろうとしたら止める（一覧の中で条件を変えるのは止めない）
  const blocker = useBlocker(
    ({ currentLocation, nextLocation }) => dirty && currentLocation.pathname !== nextLocation.pathname,
  )

  // 再読み込み・タブを閉じるときは、ブラウザの確認を出す
  useEffect(() => {
    if (!dirty) return
    const onBeforeUnload = (e: BeforeUnloadEvent) => e.preventDefault()
    window.addEventListener('beforeunload', onBeforeUnload)
    return () => window.removeEventListener('beforeunload', onBeforeUnload)
  }, [dirty])

  return { editing, changes, dirty, toggle, start, finish, blocker }
}
