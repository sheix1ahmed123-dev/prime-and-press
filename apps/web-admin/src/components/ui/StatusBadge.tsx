import type { ReactNode } from "react";

type StatusVariant =
  | "success"
  | "warning"
  | "danger"
  | "neutral";

interface StatusBadgeProps {
  variant?: StatusVariant;
  children: ReactNode;
}

const variants: Record<StatusVariant, string> = {
  success: "bg-positive-soft text-positive-text",
  warning: "bg-warning-soft text-warning-text",
  danger: "bg-danger-soft text-danger-text",
  neutral: "bg-surface-muted text-ink-secondary",
};

export function StatusBadge({
  variant = "neutral",
  children,
}: StatusBadgeProps) {
  return (
    <span
      className={[
        "inline-flex items-center rounded-md",
        "px-2.5 py-1 text-xs font-medium",
        variants[variant],
      ].join(" ")}
    >
      {children}
    </span>
  );
}
