type Props = {
  rate: number
  thin?: boolean
  label?: string
}

// プログレスバー（プロトタイプの .bar）
export function ProgressBar({ rate, thin, label }: Props) {
  const value = Math.min(100, Math.max(0, rate))
  return (
    <div
      className={`overflow-hidden rounded-full bg-line ${thin ? 'h-[7px]' : 'h-2.5'}`}
      role="progressbar"
      aria-valuenow={value}
      aria-valuemin={0}
      aria-valuemax={100}
      aria-label={label}
    >
      <i className="block h-full rounded-full bg-brand transition-[width] duration-300" style={{ width: `${value}%` }} />
    </div>
  )
}
