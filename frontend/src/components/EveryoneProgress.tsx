import { useState } from 'react'
import { Link } from 'react-router'
import { useEveryoneAll, type Everyone, type UserSummary } from '../api/instruments'
import { Avatar } from './Avatar'
import { ProgressBar } from './ProgressBar'

type GroupProps = {
  title: string
  kind: 'learned' | 'unlearned'
  users: UserSummary[]
  count: number
  more: number
  onShowAll: () => void
}

// 「覚えている人」「まだの人」のアイコン一覧（プロトタイプの userGroup）
function UserGroup({ title, kind, users, count, more, onShowAll }: GroupProps) {
  return (
    <div className="mt-4">
      <div
        className={`mb-2 flex items-baseline gap-1.5 text-[13px] font-bold ${kind === 'learned' ? 'text-brand-ink' : 'text-muted'}`}
      >
        {title}
        <span className="font-normal text-muted">{count}人</span>
      </div>
      {count === 0 ? (
        <div className="hint">いません</div>
      ) : (
        <ul className="m-0 grid list-none grid-cols-[repeat(auto-fill,minmax(64px,1fr))] gap-x-1.5 gap-y-2.5 p-0" aria-label={title}>
          {users.map((user) => (
            <li key={user.id}>
              {/* 押すと、その人のホーム（自分なら自分のホーム）へ */}
              <Link
                to={user.me ? '/' : `/users/${user.id}`}
                className={`flex flex-col items-center gap-1 rounded-[10px] px-0.5 py-1 text-center text-xs text-ink no-underline active:bg-bg ${kind === 'unlearned' ? '[&_.avatar]:opacity-70' : ''}`}
              >
                <Avatar nickname={user.nickname} avatarUrl={user.avatar_url} colorId={user.me ? undefined : user.id} />
                <span className="leading-[1.3] break-all">
                  {user.nickname}
                  {user.me && <small className="block text-[10px] text-muted">（あなた）</small>}
                </span>
              </Link>
            </li>
          ))}
        </ul>
      )}
      {more > 0 && (
        <button type="button" className="chip mt-2" onClick={onShowAll}>
          他{more}人をすべて表示
        </button>
      )}
    </div>
  )
}

// 器具詳細の「みんなの習得状況」（要件6-2、プロトタイプの renderDetail の下半分）
export function EveryoneProgress({ instrumentId, everyone }: { instrumentId: number; everyone: Everyone }) {
  const [showAll, setShowAll] = useState(false)
  const { data: all } = useEveryoneAll(instrumentId, showAll)
  // 全員分が届くまでは、最初の20人ずつを表示しておく
  const shown = showAll && all ? all : everyone

  return (
    <div className="card">
      <div className="text-lg font-bold">
        {shown.users}人中{shown.learned}人が習得済み（{shown.rate}％）
      </div>
      <div className="mt-2">
        <ProgressBar rate={shown.rate} thin label="みんなの習得率" />
      </div>
      <div className="hint mt-1.5">あなたを含む、登録している全ユーザーの人数です</div>
      <UserGroup
        title="覚えている人"
        kind="learned"
        users={shown.learned_users}
        count={shown.learned}
        more={shown.more_learned}
        onShowAll={() => setShowAll(true)}
      />
      <UserGroup
        title="まだの人"
        kind="unlearned"
        users={shown.unlearned_users}
        count={shown.users - shown.learned}
        more={shown.more_unlearned}
        onShowAll={() => setShowAll(true)}
      />
      <p className="hint mt-3">アイコンをタップすると、その人のホーム画面を見られます</p>
    </div>
  )
}
