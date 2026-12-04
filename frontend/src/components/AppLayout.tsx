import { Outlet } from 'react-router'

// すべての画面の外枠（幅560pxまで、中央寄せ）
export function AppLayout() {
  return (
    <div className="app">
      <Outlet />
    </div>
  )
}
