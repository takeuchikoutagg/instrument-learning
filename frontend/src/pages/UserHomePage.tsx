import { Navigate, useLocation, useNavigate, useParams } from 'react-router'
import { NETWORK_ERROR_MESSAGE } from '../api/client'
import { useUserHome, useUserLearnedInstruments } from '../api/users'
import { Avatar } from '../components/Avatar'
import { Header } from '../components/Header'
import { InstrumentCardView } from '../components/InstrumentCardView'
import { ProgressCards } from '../components/ProgressCards'
import { SectionTitle } from '../components/SectionTitle'
import { useInfiniteScroll } from '../features/useInfiniteScroll'

// 他のユーザーのホーム（要件4-5、プロトタイプの renderUserHome）。閲覧のみ
export function UserHomePage() {
  const id = Number(useParams().id)
  const navigate = useNavigate()
  const location = useLocation()
  const { data: user, isError } = useUserHome(id)
  const learned = useUserLearnedInstruments(id, Boolean(user && !user.me))
  const sentinel = useInfiniteScroll({
    hasNextPage: learned.hasNextPage,
    isFetchingNextPage: learned.isFetchingNextPage,
    fetchNextPage: learned.fetchNextPage,
  })

  // 自分なら自分のホームへ。見られない・存在しないユーザーもホームへ（プロトタイプと同じ）
  if (!Number.isInteger(id) || id <= 0 || user === null || user?.me) return <Navigate to="/" replace />

  // アプリの中から来たときはひとつ前の画面（器具詳細など）へ。URL を直接開いたときはホームへ
  const goBack = () => (location.key === 'default' ? navigate('/') : navigate(-1))
  const instruments = learned.data?.pages.flatMap((page) => page.instruments) ?? []
  const total = learned.data?.pages[0]?.total ?? 0

  return (
    <>
      <Header title={user ? `${user.nickname}さんのホーム` : ''} back={goBack} />
      <main className="page">
        {!user ? (
          <div className="py-10 text-center text-muted" role="status">
            {isError ? NETWORK_ERROR_MESSAGE : '読み込み中…'}
          </div>
        ) : (
          <>
            <div className="card flex items-center gap-3">
              <Avatar nickname={user.nickname} avatarUrl={user.avatar_url} colorId={user.id} />
              <div>
                <div className="text-base font-bold">{user.nickname}</div>
                <div className="text-xs text-muted">閲覧のみ（変更はできません）</div>
              </div>
            </div>

            <ProgressCards progress={user.progress} isError={false} linkDepartments={false} />

            <SectionTitle>{`習得済みの器具（${learned.data ? total : user.progress.overall.learned}種類）`}</SectionTitle>
            {learned.isPending ? (
              <div className="py-6 text-center text-sm text-muted" role="status">
                読み込み中…
              </div>
            ) : learned.isError ? (
              <div className="py-6 text-center text-sm text-muted" role="status">
                {NETWORK_ERROR_MESSAGE}
              </div>
            ) : instruments.length === 0 ? (
              <div className="card px-2.5 py-10 text-center text-muted">まだ習得済みの器具はありません</div>
            ) : (
              <>
                <div className="grid grid-cols-2 gap-2.5 min-[480px]:grid-cols-3">
                  {instruments.map((instrument) => (
                    <InstrumentCardView key={instrument.id} instrument={instrument} hideBadge />
                  ))}
                </div>
                <div ref={sentinel} data-testid="list-end" />
                {learned.isFetchingNextPage && (
                  <div className="py-4 text-center text-sm text-muted" role="status">
                    読み込み中…
                  </div>
                )}
              </>
            )}
          </>
        )}
      </main>
    </>
  )
}
