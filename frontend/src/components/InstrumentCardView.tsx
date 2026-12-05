import { Link } from 'react-router'
import type { InstrumentCard } from '../api/instruments'
import { InstrumentImage } from './InstrumentImage'
import { LearnedBadge } from './LearnedBadge'

type Props = {
  instrument: InstrumentCard
  // 他のユーザーのホームでは、自分の習得状況のバッジを出さない（プロトタイプの renderUserHome）
  hideBadge?: boolean
  // 編集モードのときだけ渡す。押すと習得状況が切り替わる（要件5-7）
  edit?: {
    learned: boolean // 変更後の状態
    changed: boolean
    onToggle: () => void
  }
}

// 器具一覧のカード（プロトタイプの itemCard）。
// 普段は押すと器具詳細へ移動し、編集モードでは押すたびに習得状況が切り替わる
export function InstrumentCardView({ instrument, edit, hideBadge }: Props) {
  const learned = edit ? edit.learned : instrument.learned
  const status = learned ? '習得済み' : '未習得'

  const body = (
    <>
      <InstrumentImage imageUrl={instrument.image_url} departmentId={instrument.departments[0]?.id} />
      {!hideBadge && <LearnedBadge learned={learned} className="absolute top-2 left-2" />}
      {edit && (
        <span className={`check ${learned ? 'check-on' : ''}`} aria-hidden="true">
          {learned ? '✓' : ''}
        </span>
      )}
      <div className="px-2.5 pt-2 pb-2.5">
        <div className="text-sm leading-[1.35] font-bold">{instrument.name}</div>
        <div className="mt-0.5 text-[11px] leading-[1.35] text-muted">
          {instrument.departments.map((d) => d.name).join('・')}
        </div>
      </div>
    </>
  )

  if (edit) {
    return (
      <button
        type="button"
        className={`item ${edit.changed ? 'item-changed' : ''}`}
        aria-label={`${instrument.name}（${status}）：タップで切り替え`}
        aria-pressed={learned}
        onClick={edit.onToggle}
      >
        {body}
      </button>
    )
  }

  return (
    <Link
      className="item"
      to={`/instruments/${instrument.id}`}
      aria-label={hideBadge ? instrument.name : `${instrument.name}（${status}）`}
    >
      {body}
    </Link>
  )
}
