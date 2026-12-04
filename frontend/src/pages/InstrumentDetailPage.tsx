import { useCallback, useState } from 'react'
import { Link, Navigate, useLocation, useNavigate, useParams } from 'react-router'
import { NETWORK_ERROR_MESSAGE } from '../api/client'
import { useInstrument, useSetLearned, type InstrumentDetail } from '../api/instruments'
import { Header } from '../components/Header'
import { InstrumentImage } from '../components/InstrumentImage'
import { SectionTitle } from '../components/SectionTitle'
import { Switch } from '../components/Switch'
import { Toast } from '../components/Toast'

const SAVE_FAILED_MESSAGE = '保存できませんでした。時間をおいてお試しください'

// 写真のクレジット（設計8-1）。写真がなければ仮画像
function Credit({ instrument }: { instrument: InstrumentDetail }) {
  const { author, license, source_url: sourceUrl } = instrument.image_credit
  if (!instrument.image_url) return <div className="mt-1.5 text-[11px] text-muted">画像：仮画像</div>

  const parts = [author, license].filter((part): part is string => Boolean(part))
  return (
    <div className="mt-1.5 text-[11px] text-muted">
      画像：{parts.join('／')}
      {sourceUrl && (
        <>
          {parts.length > 0 && '／'}
          <a href={sourceUrl} target="_blank" rel="noopener noreferrer">
            出典
          </a>
        </>
      )}
    </div>
  )
}

// 器具詳細（プロトタイプの renderDetail）
export function InstrumentDetailPage() {
  const id = Number(useParams().id)
  const navigate = useNavigate()
  const location = useLocation()
  const { data: instrument, isPending, isError } = useInstrument(id)
  const setLearned = useSetLearned()
  const [toast, setToast] = useState<string | null>(null)
  const clearToast = useCallback(() => setToast(null), [])

  // アプリの中から来たときはひとつ前の画面（条件つきの一覧など）へ。URL を直接開いたときは一覧へ
  const goBack = () => (location.key === 'default' ? navigate('/instruments') : navigate(-1))

  // 存在しない器具は一覧へ（プロトタイプと同じ）
  if (!Number.isInteger(id) || id <= 0 || instrument === null) return <Navigate to="/instruments" replace />

  // 保存中は、押した後の状態を先に見せる。失敗したら元に戻る
  const learned = setLearned.isPending ? setLearned.variables.learned : (instrument?.learned ?? false)

  const onToggle = (next: boolean) => {
    setLearned.mutate(
      { id, learned: next },
      {
        onSuccess: () => setToast(next ? '習得済みにしました' : '未習得に戻しました'),
        onError: () => setToast(SAVE_FAILED_MESSAGE),
      },
    )
  }

  return (
    <>
      <Header title="器具詳細" back={goBack} />
      <main className="page">
        {isPending || isError || !instrument ? (
          <div className="py-10 text-center text-muted" role="status">
            {isError ? NETWORK_ERROR_MESSAGE : '読み込み中…'}
          </div>
        ) : (
          <>
            <InstrumentImage
              className="photo"
              imageUrl={instrument.image_url}
              departmentId={instrument.departments[0]?.id}
              alt={`${instrument.name}の写真`}
            />
            <Credit instrument={instrument} />
            <h2 className="mt-3.5 mb-1.5 text-[22px] font-bold">{instrument.name}</h2>
            <div className="flex flex-wrap gap-1.5">
              {instrument.departments.map((d) => (
                <Link key={d.id} className="tag" to={`/instruments?dept=${d.id}`}>
                  {d.name}
                </Link>
              ))}
            </div>

            <SectionTitle>自分の習得状況</SectionTitle>
            <div className="card stack">
              <div className="flex items-center justify-between gap-3">
                <div>
                  <div className="font-bold">{learned ? '習得済み' : '未習得'}</div>
                  <div className="hint">スイッチで切り替えられます</div>
                </div>
                <Switch
                  checked={learned}
                  disabled={setLearned.isPending}
                  label="習得済みにする"
                  onChange={onToggle}
                />
              </div>
              <div className="guide">写真を見ただけで名前が言えたら『習得済み』にしましょう</div>
            </div>

            {/* みんなの習得状況は段階7で作る */}
            <SectionTitle>みんなの習得状況</SectionTitle>
            <div className="card">
              <p className="m-0 text-center text-sm text-muted">準備中です</p>
            </div>
          </>
        )}
      </main>
      <Toast message={toast} onDone={clearToast} />
    </>
  )
}
