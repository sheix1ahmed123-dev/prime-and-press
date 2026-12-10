import type { HTMLAttributes } from "react";

export function Card({
  children,
  className = "",
  ...props
}: HTMLAttributes<HTMLDivElement>) {
  return (
    <div
      {...props}
      className={[
        "rounded-panel border border-border",
        "bg-canvas p-5 shadow-panel",
        className,
      ].join(" ")}
    >
      {children}
    </div>
  );
}
