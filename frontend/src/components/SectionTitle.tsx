// 「全体の学習進捗」などの小見出し（プロトタイプの .section-title）
export function SectionTitle({ children }: { children: string }) {
  return <h2 className="mx-1 mt-[22px] mb-2 text-sm font-semibold text-muted">{children}</h2>
}
