// プロフィール画像。未設定ならニックネームの頭文字を表示する（プロトタイプの avatarHtml）

type Props = {
  nickname: string
  avatarUrl: string | null
  size?: 'sm' | 'md' | 'lg'
}

export function Avatar({ nickname, avatarUrl, size = 'md' }: Props) {
  const sizeClass = size === 'md' ? '' : ` avatar-${size}`
  if (avatarUrl) return <img className={`avatar${sizeClass}`} src={avatarUrl} alt="" />

  const initial = [...nickname.trim()][0] ?? '?'
  return (
    <span className={`avatar${sizeClass}`} aria-hidden="true">
      {initial}
    </span>
  )
}
