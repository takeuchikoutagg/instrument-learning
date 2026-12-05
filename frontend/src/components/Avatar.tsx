// プロフィール画像。未設定ならニックネームの頭文字を表示する（プロトタイプの avatarHtml）

// 他の人の頭文字アイコンの色（プロトタイプの AVATAR_COLORS）。ユーザー ID で選ぶ
const AVATAR_COLORS = ['#0f766e', '#2563eb', '#9333ea', '#db2777', '#ea580c', '#ca8a04', '#16a34a', '#0891b2', '#64748b']

type Props = {
  nickname: string
  avatarUrl: string | null
  size?: 'sm' | 'md' | 'lg'
  // 他の人のアイコンのときだけ渡す。自分は今までどおりの色
  colorId?: number
}

export function Avatar({ nickname, avatarUrl, size = 'md', colorId }: Props) {
  const sizeClass = size === 'md' ? '' : ` avatar-${size}`
  if (avatarUrl) return <img className={`avatar${sizeClass}`} src={avatarUrl} alt="" />

  const initial = [...nickname.trim()][0] ?? '?'
  const style = colorId === undefined ? undefined : { background: AVATAR_COLORS[colorId % AVATAR_COLORS.length] }
  return (
    <span className={`avatar${sizeClass}`} style={style} aria-hidden="true">
      {initial}
    </span>
  )
}
