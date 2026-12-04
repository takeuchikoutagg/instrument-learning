import type { ReactNode } from 'react'
import { Link, useNavigate } from 'react-router'
import { useMe } from '../api/auth'
import { Avatar } from './Avatar'

type Props = {
  title: string
  // 戻る先の URL、または戻るときの処理
  back?: string | (() => void)
  right?: ReactNode
}

// ログイン後のすべての画面で、右上に自分のアイコンを表示する（タップでホームへ。要件12章）
export function Header({ title, back, right }: Props) {
  const navigate = useNavigate()
  const { data: me } = useMe()

  return (
    <header className="top-header">
      {back && (
        <button type="button" className="icon-btn" aria-label="戻る" onClick={() => (typeof back === 'string' ? navigate(back) : back())}>
          ←
        </button>
      )}
      <h1>{title}</h1>
      {right}
      {me && (
        <Link className="home-link" to="/" aria-label={`ホームへ（${me.nickname}）`}>
          <Avatar nickname={me.nickname} avatarUrl={me.avatar_url} size="sm" />
        </Link>
      )}
    </header>
  )
}
