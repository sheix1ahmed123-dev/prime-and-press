import type {
  ButtonHTMLAttributes,
} from "react";

type ButtonVariant =
  | "primary"
  | "secondary"
  | "outline"
  | "danger";

interface ButtonProps
  extends ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: ButtonVariant;
  fullWidth?: boolean;
}

const variants: Record<ButtonVariant, string> = {
  primary:
    "bg-brand text-white border-brand hover:bg-brand-hover",

  secondary:
    "bg-surface-muted text-ink border-border hover:bg-border",

  outline:
    "bg-canvas text-ink border-border-strong hover:bg-surface",

  danger:
    "bg-danger-text text-white border-danger-text hover:brightness-90",
};

export function Button({
  variant = "primary",
  fullWidth = false,
  type = "button",
  className = "",
  children,
  ...props
}: ButtonProps) {
  return (
    <button
      {...props}
      type={type}
      className={[
        "inline-flex min-h-11 items-center justify-center",
        "gap-2 rounded-control border px-4 py-2",
        "text-sm font-semibold transition-colors",
        "disabled:opacity-50",
        variants[variant],
        fullWidth ? "w-full" : "",
        className,
      ].join(" ")}
    >
      {children}
    </button>
  );
}
