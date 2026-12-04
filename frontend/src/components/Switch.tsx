type Props = {
  checked: boolean
  disabled?: boolean
  label: string
  onChange: (checked: boolean) => void
}

// オン・オフのスイッチ（プロトタイプの .switch）
export function Switch({ checked, disabled, label, onChange }: Props) {
  return (
    <label className="switch">
      <input
        type="checkbox"
        role="switch"
        checked={checked}
        disabled={disabled}
        aria-label={label}
        onChange={(e) => onChange(e.target.checked)}
      />
      <span className="slider" />
    </label>
  )
}
