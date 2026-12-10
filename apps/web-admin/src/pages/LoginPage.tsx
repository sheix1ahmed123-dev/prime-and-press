import {
  useState,
  type FormEvent,
} from "react";

import { Eye, EyeOff } from "lucide-react";

import { Brand } from "../components/Brand";

import {
  Button,
  Card,
  Input,
} from "../components/ui";

export function LoginPage() {
  const [showPassword, setShowPassword] = useState(false);

  const [message, setMessage] = useState("");

  function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();

    setMessage(
      "Authentication is not available yet. Please check back after setup."
    );
  }

  return (
    <main className="flex min-h-dvh items-center justify-center bg-surface px-4 py-8">

      <div className="w-full max-w-[420px]">

        <Brand />

        <Card className="mt-7 p-6 sm:p-8">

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

            {message && (
              <p
                role="status"
                className="rounded-control border border-border bg-surface p-3 text-sm text-ink-secondary"
              >
                {message}
              </p>
            )}

            <Button type="submit" fullWidth>
              Sign in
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
