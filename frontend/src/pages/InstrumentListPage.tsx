import { useCallback, useEffect, useRef, useState, type ChangeEvent } from 'react'
import { useSearchParams } from 'react-router'
import { NETWORK_ERROR_MESSAGE } from '../api/client'
import { useInstruments, useSaveLearnings } from '../api/instruments'
import { useProgress } from '../api/progress'
import { ConfirmDialog } from '../components/ConfirmDialog'
import { DepartmentSheet } from '../components/DepartmentSheet'
import { Header } from '../components/Header'
import { InstrumentCardView } from '../components/InstrumentCardView'
import { Toast } from '../components/Toast'
import { useEditMode } from '../features/editMode'
import {
  STATUS_OPTIONS,
  filtersToSearch,
  hasFilters,
  parseFilters,
  type ListFilters,
} from '../features/listFilters'

const SEARCH_DELAY_MS = 200
const SAVE_FAILED_MESSAGE = '保存できませんでした。時間をおいてお試しください'

// 器具一覧（プロトタイプの renderList）。絞り込み条件は URL に持つ（設計7-1）
export function InstrumentListPage() {
  const [searchParams, setSearchParams] = useSearchParams()
  const filters = parseFilters(searchParams)
  const { data, isPending, isError, hasNextPage, isFetchingNextPage, fetchNextPage } = useInstruments(filters)
  const { data: progress } = useProgress()
  const [sheetOpen, setSheetOpen] = useState(false)

  // ---- 編集モード（まとめて編集。要件5-7） ----
  const edit = useEditMode()
  const save = useSaveLearnings()
  const [toast, setToast] = useState<string | null>(null)
  const clearToast = useCallback(() => setToast(null), [])
  const [confirmingCancel, setConfirmingCancel] = useState(false)

  const onSave = () => {
    const count = edit.changes.size
    save.mutate(
      [...edit.changes].map(([id, learned]) => ({ instrument_id: id, learned })),
      {
        onSuccess: () => {
          edit.finish()
          setToast(`${count}件の習得状況を保存しました`)
        },
        // 失敗したら、編集モードと変更はそのまま残す（もう一度保存できる）
        onError: () => setToast(SAVE_FAILED_MESSAGE),
      },
    )
  }

  // 変更がなければ確認せずに戻る。変更があれば「変更を破棄しますか？」
  const onCancel = () => (edit.changes.size === 0 ? edit.finish() : setConfirmingCancel(true))

  // 条件を変えたら URL を書き換える。履歴は増やさない（プロトタイプと同じ）
  const update = useCallback(
    (patch: Partial<ListFilters>) => {
      setSearchParams((prev) => filtersToSearch({ ...parseFilters(prev), ...patch }), { replace: true })
    },
    [setSearchParams],
  )

  // ---- 検索欄：日本語の変換中は絞り込まず、確定してから反映する ----
  const [text, setText] = useState(filters.q)
  const timer = useRef<number | undefined>(undefined)
  const scheduleSearch = (value: string) => {
    window.clearTimeout(timer.current)
    timer.current = window.setTimeout(() => update({ q: value }), SEARCH_DELAY_MS)
  }
  useEffect(() => () => window.clearTimeout(timer.current), [])
  const onSearchChange = (e: ChangeEvent<HTMLInputElement>) => {
    setText(e.target.value)
    if (!(e.nativeEvent as InputEvent).isComposing) scheduleSearch(e.target.value)
  }

  // ---- 無限スクロール：一番下の目印が見えてきたら続きを読み込む ----
  const sentinel = useRef<HTMLDivElement>(null)
  useEffect(() => {
    const target = sentinel.current
    if (!target || !hasNextPage) return
    const observer = new IntersectionObserver(
      (entries) => {
        if (entries.some((entry) => entry.isIntersecting) && !isFetchingNextPage) void fetchNextPage()
      },
      { rootMargin: '200px' },
    )
    observer.observe(target)
    return () => observer.disconnect()
  }, [hasNextPage, isFetchingNextPage, fetchNextPage])

  const instruments = data?.pages.flatMap((page) => page.instruments) ?? []
  const total = data?.pages[0]?.total ?? 0
  const departmentName = (id: number) => progress?.departments.find((d) => d.id === id)?.name ?? ''

  return (
    <>
      <Header
        title="器具一覧"
        back="/"
        right={
          !edit.editing && (
            <button type="button" className="btn btn-sm btn-secondary" onClick={edit.start}>
              編集
            </button>
          )
        }
      />
      <main className={`page ${edit.editing ? 'page-with-bar' : ''}`}>
        <div className="toolbar">
          <label className="search">
            <span aria-hidden="true">🔍</span>
            <span className="sr-only">器具名で検索</span>
            <input
              type="search"
              placeholder="器具名で検索（例：ペア）"
              autoComplete="off"
              enterKeyHint="search"
              value={text}
              onChange={onSearchChange}
              onCompositionEnd={(e) => scheduleSearch(e.currentTarget.value)}
              onKeyDown={(e) => {
                if (e.key === 'Enter' && !e.nativeEvent.isComposing) e.currentTarget.blur()
              }}
            />
          </label>

          <div className="seg" role="radiogroup" aria-label="習得状況">
            {STATUS_OPTIONS.map(({ value, label }) => (
              <label key={value}>
                <input
                  type="radio"
                  name="status"
                  value={value}
                  checked={filters.status === value}
                  onChange={() => update({ status: value })}
                />
                <span>{label}</span>
              </label>
            ))}
          </div>

          <div className="filter-row">
            <button
              type="button"
              className={`chip ${filters.departmentIds.length ? 'chip-on' : ''}`}
              onClick={() => setSheetOpen(true)}
            >
              診療科{filters.departmentIds.length ? `（${filters.departmentIds.length}）` : ''} ▾
            </button>
            {filters.departmentIds.map((id) => (
              <button
                key={id}
                type="button"
                className="chip chip-on"
                aria-label={`${departmentName(id)}の絞り込みを外す`}
                onClick={() => update({ departmentIds: filters.departmentIds.filter((x) => x !== id) })}
              >
                {departmentName(id)} ×
              </button>
            ))}
          </div>
        </div>

        {edit.editing && (
          <div className="edit-banner">編集モード：カードをタップして習得状況を切り替え、最後に「保存」を押してください</div>
        )}
        <div className="mx-0.5 mt-1 mb-2 flex items-center justify-between text-[13px] text-muted">
          <span>{data ? `${total}種類` : ''}</span>
          {hasFilters(filters) && (
            <button
              type="button"
              className="chip"
              onClick={() => {
                window.clearTimeout(timer.current)
                setText('')
                update({ q: '', status: 'all', departmentIds: [] })
              }}
            >
              条件をクリア
            </button>
          )}
        </div>

        {isPending ? (
          <div className="px-2.5 py-10 text-center text-muted" role="status">
            読み込み中…
          </div>
        ) : isError && !data ? (
          <div className="px-2.5 py-10 text-center text-muted" role="status">
            {NETWORK_ERROR_MESSAGE}
          </div>
        ) : instruments.length === 0 ? (
          <div className="px-2.5 py-10 text-center text-muted">条件に合う器具がありません</div>
        ) : (
          <>
            <div className="grid grid-cols-2 gap-2.5 min-[480px]:grid-cols-3">
              {instruments.map((instrument) => (
                <InstrumentCardView
                  key={instrument.id}
                  instrument={instrument}
                  edit={
                    edit.editing
                      ? {
                          learned: edit.changes.get(instrument.id) ?? instrument.learned,
                          changed: edit.changes.has(instrument.id),
                          onToggle: () => edit.toggle(instrument.id, instrument.learned),
                        }
                      : undefined
                  }
                />
              ))}
            </div>
            <div ref={sentinel} data-testid="list-end" />
            {isFetchingNextPage && (
              <div className="py-4 text-center text-sm text-muted" role="status">
                読み込み中…
              </div>
            )}
          </>
        )}
      </main>

      {edit.editing && (
        <div className="edit-bar">
          <div className="flex-1 text-[13px] text-muted">
            変更 <b className="text-[15px] text-[#b45309]">{edit.changes.size}</b> 件
          </div>
          <button type="button" className="btn btn-sm btn-ghost" onClick={onCancel} disabled={save.isPending}>
            キャンセル
          </button>
          <button type="button" className="btn btn-sm" onClick={onSave} disabled={edit.changes.size === 0 || save.isPending}>
            保存
          </button>
        </div>
      )}

      {/* キャンセル、または保存せずに画面を離れるときの確認（要件5-7） */}
      {(confirmingCancel || edit.blocker.state === 'blocked') && (
        <ConfirmDialog
          title="変更を破棄しますか？"
          message={`保存していない変更が${edit.changes.size}件あります。破棄すると元の状態に戻ります。`}
          okLabel="破棄する"
          danger
          onOk={() => {
            setConfirmingCancel(false)
            edit.finish()
            if (edit.blocker.state === 'blocked') edit.blocker.proceed()
          }}
          onCancel={() => {
            setConfirmingCancel(false)
            if (edit.blocker.state === 'blocked') edit.blocker.reset()
          }}
        />
      )}

      <Toast message={toast} onDone={clearToast} />

      {sheetOpen && (
        <DepartmentSheet
          selected={filters.departmentIds}
          onClose={() => setSheetOpen(false)}
          onApply={(departmentIds) => {
            setSheetOpen(false)
            update({ departmentIds })
          }}
        />
      )}
    </>
  )
}
