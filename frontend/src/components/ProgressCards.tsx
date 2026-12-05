import { Link } from 'react-router'
import { NETWORK_ERROR_MESSAGE } from '../api/client'
import type { Progress } from '../api/progress'
import { ProgressBar } from './ProgressBar'
import { SectionTitle } from './SectionTitle'

function Status({ failed }: { failed: boolean }) {
  return (
    <div className="py-2 text-center text-sm text-muted" role="status">
      {failed ? NETWORK_ERROR_MESSAGE : '読み込み中…'}
    </div>
  )
}

type Props = {
  progress: Progress | undefined
  isError: boolean
  // 自分のホームでは診療科を一覧へのリンクにする。他のユーザーのホームではリンクにしない（要件4-5）
  linkDepartments: boolean
}

// 「全体の学習進捗」と「診療科ごとの学習進捗」（プロトタイプの renderHome・renderUserHome）
export function ProgressCards({ progress, isError, linkDepartments }: Props) {
  return (
    <>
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
            {progress.departments.map((d) => {
              const row = (
                <>
                  <div className="mb-1.5 flex items-baseline justify-between">
                    <span className="font-semibold">
                      {d.name}
                      {linkDepartments && ' ›'}
                    </span>
                    <span className="text-[13px] text-muted">
                      <b className="text-[15px] text-ink">{d.learned}</b> / {d.total}種類（{d.rate}％）
                    </span>
                  </div>
                  <ProgressBar rate={d.rate} thin label={`${d.name}の習得率`} />
                </>
              )
              return (
                <li key={d.id} className="border-line [&+&]:border-t">
                  {linkDepartments ? (
                    // 選ぶと、その診療科で絞り込んだ器具一覧を開く（要件4-2）
                    <Link to={`/instruments?dept=${d.id}`} className="block px-1 py-3 text-inherit no-underline">
                      {row}
                    </Link>
                  ) : (
                    <div className="px-1 py-3">{row}</div>
                  )}
                </li>
              )
            })}
          </ul>
        ) : (
          <div className="py-3">
            <Status failed={isError} />
          </div>
        )}
      </div>
    </>
  )
}
