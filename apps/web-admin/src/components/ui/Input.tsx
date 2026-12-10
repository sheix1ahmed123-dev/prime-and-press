import {
  useId,
  type InputHTMLAttributes,
} from "react";

interface InputProps
  extends InputHTMLAttributes<HTMLInputElement> {
  label: string;
  error?: string;
  hint?: string;
}

export function Input({
  label,
  error,
  hint,
  id,
  className = "",
  ...props
}: InputProps) {
  const generatedId = useId();
  const inputId = id ?? generatedId;
  const descriptionId = `${inputId}-description`;

  return (
    <div className="flex w-full flex-col gap-1.5">
      <label
        htmlFor={inputId}
        className="text-sm font-medium text-ink"
      >
        {label}
      </label>

      <input
        {...props}
        id={inputId}
        aria-invalid={Boolean(error)}
        aria-describedby={
          error || hint ? descriptionId : undefined
        }
        className={[
          "min-h-11 w-full rounded-control border",
          "bg-canvas px-3 py-2 text-sm text-ink",
          "placeholder:text-ink-muted",
          "disabled:bg-surface-muted disabled:opacity-60",
          error ? "border-danger" : "border-border-strong",
          className,
        ].join(" ")}
      />

      {(error || hint) && (
        <p
          id={descriptionId}
          role={error ? "alert" : undefined}
          className={
            error
              ? "text-xs text-danger-text"
              : "text-xs text-ink-muted"
          }
        >
          {error ?? hint}
        </p>
      )}
    </div>
  );
}
