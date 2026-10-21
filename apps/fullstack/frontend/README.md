# Frontend

Next.js and React dashboard for current signals, exploration, comparison, time cuts, timelines, and hypotheses. The interface and domain identifiers remain in Portuguese. React Query manages remote data; Radix primitives and Tailwind support the UI.

Run `make frontend` from the [repository root](../../../README.md). It connects to the local API on port `5001` and serves the dashboard at `http://127.0.0.1:3000`.

If the access screen appears, enter 64 zeroes for the local demo. This passes the browser's format check; local backend authentication is disabled. Tokens are stored per tab in `sessionStorage`.

`NEXT_PUBLIC_API_URL` selects the browser API endpoint. `NEXT_PUBLIC_HYPOTHESES_SOURCE` allows explicit API or mock mode. These are public frontend settings, not a place for credentials.

The Next.js configuration uses static export. `make frontend-build` validates its production build. Vitest tests cover contracts and components; Playwright covers browser integration with separate ports and a prepared test database. See [testing](../../../docs/testing.md) for prerequisites.
