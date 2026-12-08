import { Link } from "react-router";

export function F1Header() {
  return (
    <>
      {/* มุมขวาบน: ชี้เมาส์ค้างเพื่อเรียก navbar ที่ซ่อนไว้ขึ้นมา */}
      <div className="f1-header-hover-zone" aria-hidden="true" />
      <header className="f1-navy-bg f1-header-autohide border-b-4 border-f1-brand-bright">
        <div className="h-1.5 fit:h-1 w-full bg-gradient-to-r from-f1-brand-bright via-white to-f1-brand-bright" />
        <div className="flex w-full items-center gap-3 px-6 py-3 lg:px-12 fit:px-8 fit:py-1.5">
          <span className="f1-font-display flex h-9 w-9 fit:h-7 fit:w-7 items-center justify-center rounded-sm bg-f1-brand-bright text-sm font-bold text-f1-ink">
            01
          </span>
          <Link to="/gpio" className="f1-font-display text-xl fit:text-lg font-bold tracking-wide text-white">
            I-DOJO <span className="text-f1-brand-bright">PIT 1</span>
          </Link>
          <nav className="f1-font-display ml-auto flex gap-4 text-sm font-medium tracking-wide text-zinc-300">
            <Link to="/gpio" className="hover:text-white">
              GPIO
            </Link>
          </nav>
        </div>
      </header>
    </>
  );
}
