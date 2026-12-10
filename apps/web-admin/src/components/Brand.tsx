export function Brand() {
  return (
    <div className="flex flex-col items-center text-center">
      <img
        src="/prime-and-press.svg"
        alt=""
        width={64}
        height={64}
        className="mb-4 h-16 w-16"
      />

      <h1 className="text-3xl font-bold tracking-tight text-ink sm:text-4xl">
        Prime &amp; Press
      </h1>

      <p className="mt-2 text-[11px] font-medium uppercase tracking-[0.16em] text-ink-muted">
        Restaurant Management System
      </p>
    </div>
  );
}
