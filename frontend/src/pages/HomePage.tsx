import { Link } from 'react-router'
import { useMe } from '../api/auth'
import { Avatar } from '../components/Avatar'
import { Header } from '../components/Header'

// ホーム画面（プロトタイプの renderHome）。進捗は段階3で追加する
export function HomePage() {
  const { data: me } = useMe()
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
      </main>
    </>
  )
}
