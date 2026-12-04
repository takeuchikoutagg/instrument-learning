import { Link } from 'react-router'
import type { InstrumentCard } from '../api/instruments'
import { InstrumentImage } from './InstrumentImage'
import { LearnedBadge } from './LearnedBadge'

// 器具一覧のカード（プロトタイプの itemCard）。押すと器具詳細へ移動する
export function InstrumentCardView({ instrument }: { instrument: InstrumentCard }) {
  const status = instrument.learned ? '習得済み' : '未習得'
  return (
    <Link className="item" to={`/instruments/${instrument.id}`} aria-label={`${instrument.name}（${status}）`}>
      <InstrumentImage imageUrl={instrument.image_url} departmentId={instrument.departments[0]?.id} />
      <LearnedBadge learned={instrument.learned} className="absolute top-2 left-2" />
      <div className="px-2.5 pt-2 pb-2.5">
        <div className="text-sm leading-[1.35] font-bold">{instrument.name}</div>
        <div className="mt-0.5 text-[11px] leading-[1.35] text-muted">
          {instrument.departments.map((d) => d.name).join('・')}
        </div>
      </div>
    </Link>
  )
}
