import { Link } from "react-router-dom";
import { Card } from "../components/ui";

export function NotFoundPage() {
  return (
    <main className="pp-public flex min-h-dvh items-center justify-center bg-surface p-4">
      <Card className="w-full max-w-md text-center">

        <p className="text-5xl font-bold text-ink">
          404
        </p>

        <h1 className="mt-4 text-xl font-semibold">
          Page not found
        </h1>

        <p className="mt-2 text-sm text-ink-muted">
          The requested page is unavailable.
        </p>

        <Link
          to="/login"
          className="mt-6 inline-flex rounded-control bg-brand px-5 py-3 text-sm font-semibold text-white hover:bg-brand-hover"
        >
          Return to sign in
        </Link>

      </Card>
    </main>
  );
}
