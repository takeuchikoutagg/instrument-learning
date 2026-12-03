export function LearnedBadge({ learned, className = '' }: { learned: boolean; className?: string }) {
  return learned ? (
    <span className={`badge badge-learned ${className}`}>✓ 習得済み</span>
  ) : (
    <span className={`badge badge-unlearned ${className}`}>未習得</span>
  )
}
