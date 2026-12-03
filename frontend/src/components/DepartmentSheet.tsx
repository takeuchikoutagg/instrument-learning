import { useEffect, useState } from 'react'
import { useProgress } from '../api/progress'

type Props = {
  selected: number[]
  onApply: (departmentIds: number[]) => void
  onClose: () => void
}

// 診療科で絞り込むシート（プロトタイプの openDeptSheet）。
// 診療科と種類の数は、ホームと同じ /api/progress から取る
export function DepartmentSheet({ selected, onApply, onClose }: Props) {
  const { data: progress } = useProgress()
  const [checked, setChecked] = useState<number[]>(selected)

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose()
    }
    window.addEventListener('keydown', onKeyDown)
    return () => window.removeEventListener('keydown', onKeyDown)
  }, [onClose])

  const toggle = (id: number) =>
    setChecked((ids) => (ids.includes(id) ? ids.filter((x) => x !== id) : [...ids, id]))

  return (
    <div
      className="sheet-overlay"
      role="dialog"
      aria-modal="true"
      aria-labelledby="sheet-title"
      onClick={(e) => {
        if (e.target === e.currentTarget) onClose()
      }}
    >
      <div className="sheet">
        <h3 id="sheet-title" className="m-0 mb-2.5 text-[17px] font-bold">
          診療科で絞り込む
        </h3>
        <p className="hint -mt-1.5">複数選ぶと、いずれかの診療科に含まれる器具を表示します</p>
        <ul className="m-0 mb-3.5 list-none p-0">
          {(progress?.departments ?? []).map((d) => (
            <li key={d.id}>
              <label className="flex items-center gap-2.5 border-b border-line px-1 py-3 text-[15px]">
                <input
                  type="checkbox"
                  className="size-5 accent-brand"
                  checked={checked.includes(d.id)}
                  onChange={() => toggle(d.id)}
                />
                {d.name}
                <span className="ml-auto text-[13px] text-muted">{d.total}種類</span>
              </label>
            </li>
          ))}
        </ul>
        <div className="flex gap-2">
          <button type="button" className="btn btn-ghost" onClick={() => setChecked([])}>
            選択を解除
          </button>
          <button
            type="button"
            className="btn"
            onClick={() => {
              // 表示順に並べて渡す
              const order = (progress?.departments ?? []).map((d) => d.id)
              onApply([...checked].sort((a, b) => order.indexOf(a) - order.indexOf(b)))
            }}
          >
            この条件で表示
          </button>
        </div>
      </div>
    </div>
  )
}
