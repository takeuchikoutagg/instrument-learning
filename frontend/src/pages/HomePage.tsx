import { Link } from 'react-router'
import { useMe } from '../api/auth'
import { NETWORK_ERROR_MESSAGE } from '../api/client'
import { useProgress } from '../api/progress'
import { Avatar } from '../components/Avatar'
import { Header } from '../components/Header'
import { ProgressBar } from '../components/ProgressBar'

function SectionTitle({ children }: { children: string }) {
  return <h2 className="mx-1 mt-[22px] mb-2 text-sm font-semibold text-muted">{children}</h2>
}

function Status({ failed }: { failed: boolean }) {
  return (
    <div className="py-2 text-center text-sm text-muted" role="status">
      {failed ? NETWORK_ERROR_MESSAGE : '読み込み中…'}
    </div>
  )
}

// ホーム画面（プロトタイプの renderHome）
export function HomePage() {
  const { data: me } = useMe()
  const { data: progress, isError } = useProgress()
  if (!me) return null

  return (
    <>
      <Header title="ホーム" />
      <main className="page">
        <Link to="/profile" className="card flex items-center gap-3 text-inherit no-underline" aria-label="プロフィールを編集">
          <Avatar nickname={me.nickname} avatarUrl={me.avatar_url} />
          <div>
            <div className="text-base font-bold">{me.nickname}</div>
            <div className="text-xs text-muted">プロフィールを編集</div>
          </div>
          <span className="ml-auto text-muted">›</span>
        </Link>

        <SectionTitle>全体の学習進捗</SectionTitle>
        <div className="card">
          {progress ? (
            <>
              <div className="mb-2 flex items-baseline justify-between">
                <div className="text-[30px] font-extrabold tracking-[.5px]">
                  {progress.overall.learned}
                  <small className="text-[15px] font-semibold text-muted"> / {progress.overall.total}種類</small>
                </div>
                <div className="text-xl font-bold text-brand">{progress.overall.rate}％</div>
              </div>
              <ProgressBar rate={progress.overall.rate} label="全体の習得率" />
            </>
          ) : (
            <Status failed={isError} />
          )}
        </div>

        <SectionTitle>診療科ごとの学習進捗</SectionTitle>
        <div className="card px-3.5 py-1">
          {progress ? (
            <ul className="m-0 list-none p-0">
              {progress.departments.map((d) => (
                // 選ぶと、その診療科で絞り込んだ器具一覧を開く（要件4-2）
                <li key={d.id} className="border-line [&+&]:border-t">
                  <Link to={`/instruments?dept=${d.id}`} className="block px-1 py-3 text-inherit no-underline">
                    <div className="mb-1.5 flex items-baseline justify-between">
                      <span className="font-semibold">{d.name} ›</span>
                      <span className="text-[13px] text-muted">
                        <b className="text-[15px] text-ink">{d.learned}</b> / {d.total}種類（{d.rate}％）
                      </span>
                    </div>
                    <ProgressBar rate={d.rate} thin label={`${d.name}の習得率`} />
                  </Link>
                </li>
              ))}
            </ul>
          ) : (
            <div className="py-3">
              <Status failed={isError} />
            </div>
          )}
        </div>

        <div className="mt-5">
          <Link to="/instruments" className="btn">
            すべての器具を見る
          </Link>
        </div>
      </main>
    </>
  )
}
