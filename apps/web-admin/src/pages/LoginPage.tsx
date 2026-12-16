import {
  useState,
  type FormEvent,
} from "react";

import { Eye, EyeOff } from "lucide-react";
import { useNavigate } from "react-router-dom";
import { authService } from "../services/auth-service";

import { Brand } from "../components/Brand";

import {
  Button,
  Card,
  Input,
} from "../components/ui";

export function LoginPage() {
  const [showPassword, setShowPassword] = useState(false);

  const [message, setMessage] = useState("");
  const [busy, setBusy] = useState(false);
  const navigate = useNavigate();

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();

    if (busy) return;

    const form = event.currentTarget;
    const values = new FormData(form);

    setBusy(true);
    setMessage("");

    try {
      await authService.login(
        String(values.get("email") ?? ""),
        String(values.get("password") ?? ""),
        String(values.get("mfaCode") ?? "")
      );

      form.reset();
      navigate("/dashboard", { replace: true });
    } catch {
      setMessage(
        "Sign in failed. Check your credentials and authenticator code, or try again later."
      );
    } finally {
      setBusy(false);
    }
  }

  return (
    <main className="pp-public flex min-h-dvh items-center justify-center bg-surface px-4 py-8">

      <div className="w-full max-w-[420px]">

        <Brand />

        <Card className="pp-public-card mt-7 p-6 sm:p-8">

          <div className="mb-7 text-center">
            <h2 className="text-2xl font-semibold tracking-tight text-ink">
              Welcome back
            </h2>

            <p className="mt-2 text-sm text-ink-muted">
              Sign in to your workspace
            </p>
          </div>

          <form
            onSubmit={handleSubmit}
            className="space-y-5"
          >
            <Input
              label="Email address"
              name="email"
              type="email"
              placeholder="Enter your email address"
              autoComplete="username"
              maxLength={254}
              required
            />

            <div className="relative">
              <Input
                label="Password"
                name="password"
                type={showPassword ? "text" : "password"}
                placeholder="Enter your password"
                autoComplete="current-password"
                maxLength={128}
                className="pr-12"
                required
              />

              <button
                type="button"
                onClick={() => setShowPassword((value) => !value)}
                aria-label={
                  showPassword
                    ? "Hide password"
                    : "Show password"
                }
                aria-pressed={showPassword}
                className="absolute bottom-0 right-0 flex h-11 w-11 items-center justify-center rounded-control text-ink-muted hover:text-ink"
              >
                {showPassword
                  ? <EyeOff size={18} aria-hidden="true" />
                  : <Eye size={18} aria-hidden="true" />
                }
              </button>
            </div>

            <Input
              label="Authenticator code"
              name="mfaCode"
              type="text"
              inputMode="numeric"
              autoComplete="one-time-code"
              placeholder="Enter six-digit code"
              pattern="[0-9]{6}"
              maxLength={6}
            />

            {message && (
              <p
                role="status"
                className="rounded-control border border-border bg-surface p-3 text-sm text-ink-secondary"
              >
                {message}
              </p>
            )}

            <Button type="submit" fullWidth disabled={busy}>
              {busy ? "Signing in..." : "Sign in"}
            </Button>
          </form>

        </Card>

        <footer className="mt-6 text-center text-xs text-ink-muted">
          &copy; {new Date().getFullYear()} Prime &amp; Press.
          All rights reserved.
        </footer>

      </div>
    </main>
  );
}
