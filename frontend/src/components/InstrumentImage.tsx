// 器具の写真。写真がない器具は、プロトタイプと同じ「仮画像」を表示する（要件8-2）

// 仮画像の色。診療科名はコードに書かず、最初の診療科の ID で何番目の色かを決める（設計14章）
const PLACEHOLDER_COLORS = ['#2563eb', '#16a34a', '#ca8a04', '#9333ea', '#64748b', '#0f766e', '#db2777', '#ea580c']

function placeholderColor(departmentId: number | undefined): string {
  if (!departmentId) return PLACEHOLDER_COLORS[PLACEHOLDER_COLORS.length - 1]
  return PLACEHOLDER_COLORS[(departmentId - 1) % PLACEHOLDER_COLORS.length]
}

function placeholderImage(departmentId: number | undefined): string {
  const color = placeholderColor(departmentId)
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 300">
    <rect width="400" height="300" fill="${color}" opacity="0.12"/>
    <g fill="none" stroke="${color}" stroke-width="7" stroke-linecap="round" opacity="0.55">
      <circle cx="120" cy="205" r="26"/><circle cx="180" cy="225" r="26"/>
      <path d="M140 186 L300 70"/><path d="M196 202 L292 82"/>
      <path d="M168 168 l14 14"/>
    </g>
    <text x="200" y="282" text-anchor="middle" font-size="20" fill="${color}" font-family="sans-serif">仮画像</text>
  </svg>`
  return `data:image/svg+xml;charset=utf-8,${encodeURIComponent(svg)}`
}

type Props = {
  imageUrl: string | null
  departmentId: number | undefined
  className?: string
  alt?: string
}

export function InstrumentImage({ imageUrl, departmentId, className, alt = '' }: Props) {
  return <img className={className} src={imageUrl ?? placeholderImage(departmentId)} alt={alt} loading="lazy" />
}
