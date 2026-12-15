import {
  afterEach,
  beforeEach,
  describe,
  expect,
  it,
  vi,
} from "vitest";

import {
  cleanup,
  render,
  screen,
} from "@testing-library/react";

import userEvent from "@testing-library/user-event";

import {
  MemoryRouter,
  Route,
  Routes,
} from "react-router-dom";

import { LoginPage } from "../src/pages/LoginPage";
import { authService } from "../src/services/auth-service";

vi.mock("../src/services/auth-service", () => ({
  authService: {
    login: vi.fn(),
  },
}));

const loginMock = vi.mocked(authService.login);

function renderLogin() {
  return render(
    <MemoryRouter initialEntries={["/login"]}>
      <Routes>
        <Route path="/login" element={<LoginPage />} />
        <Route
          path="/dashboard"
          element={<h1>Dashboard test destination</h1>}
        />
      </Routes>
    </MemoryRouter>
  );
}

async function enterCredentials(
  user: ReturnType<typeof userEvent.setup>
) {
  await user.type(
    screen.getByLabelText("Email address"),
    "test@example.com"
  );

  await user.type(
    screen.getByLabelText("Password", { exact: true }),
    "DummyPassword123"
  );
}

async function submitLogin(
  user: ReturnType<typeof userEvent.setup>
) {
  await user.click(
    screen.getByRole("button", { name: "Sign in" })
  );
}

beforeEach(() => {
  loginMock.mockReset();
  loginMock.mockRejectedValue(
    new Error("Mock authentication rejected")
  );
});

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

describe("Prime & Press login", () => {
  it("renders the product branding", () => {
    renderLogin();

    expect(
      screen.getByRole("heading", {
        name: "Prime & Press",
      })
    ).toBeInTheDocument();
  });

  it("renders the email and password fields", () => {
    renderLogin();

    expect(
      screen.getByLabelText("Email address")
    ).toBeInTheDocument();

    expect(
      screen.getByLabelText("Password", { exact: true })
    ).toBeInTheDocument();
  });

  it("requires both credentials", () => {
    renderLogin();

    expect(
      screen.getByLabelText("Email address")
    ).toBeRequired();

    expect(
      screen.getByLabelText("Password", { exact: true })
    ).toBeRequired();
  });

  it("hides the password by default", () => {
    renderLogin();

    expect(
      screen.getByLabelText("Password", { exact: true })
    ).toHaveAttribute("type", "password");
  });

  it("supports password visibility toggling", async () => {
    const user = userEvent.setup();

    renderLogin();

    const password = screen.getByLabelText(
      "Password",
      { exact: true }
    );

    await user.click(
      screen.getByRole("button", {
        name: "Show password",
      })
    );

    expect(password).toHaveAttribute("type", "text");

    await user.click(
      screen.getByRole("button", {
        name: "Hide password",
      })
    );

    expect(password).toHaveAttribute("type", "password");
  });

  it("rejects an invalid email format", async () => {
    const user = userEvent.setup();

    renderLogin();

    const email = screen.getByLabelText("Email address");

    await user.type(email, "invalid-email");

    await user.type(
      screen.getByLabelText("Password", { exact: true }),
      "DummyPassword123"
    );

    await submitLogin(user);

    expect(email).toBeInvalid();
    expect(loginMock).not.toHaveBeenCalled();
  });

  it("does not submit empty credentials", async () => {
    const user = userEvent.setup();

    renderLogin();
    await submitLogin(user);

    expect(loginMock).not.toHaveBeenCalled();
  });

  it("denies navigation when authentication fails", async () => {
    const user = userEvent.setup();

    renderLogin();

    await enterCredentials(user);
    await submitLogin(user);

    expect(
      await screen.findByRole("status")
    ).toHaveTextContent("Sign in failed.");

    expect(loginMock).toHaveBeenCalledTimes(1);

    expect(loginMock).toHaveBeenCalledWith(
      "test@example.com",
      "DummyPassword123",
      ""
    );

    expect(
      screen.queryByRole("heading", {
        name: "Dashboard test destination",
      })
    ).not.toBeInTheDocument();

    expect(
      screen.getByRole("button", { name: "Sign in" })
    ).toBeEnabled();
  });

  it("navigates after successful authentication", async () => {
    const user = userEvent.setup();

    loginMock.mockResolvedValue({
      authenticated: true,
    });

    renderLogin();

    await enterCredentials(user);
    await submitLogin(user);

    expect(
      await screen.findByRole("heading", {
        name: "Dashboard test destination",
      })
    ).toBeInTheDocument();

    expect(loginMock).toHaveBeenCalledTimes(1);
  });

  it("passes the authenticator code to authentication", async () => {
    const user = userEvent.setup();

    loginMock.mockResolvedValue({
      authenticated: true,
    });

    renderLogin();

    await enterCredentials(user);

    await user.type(
      screen.getByLabelText("Authenticator code"),
      "123456"
    );

    await submitLogin(user);

    expect(
      await screen.findByRole("heading", {
        name: "Dashboard test destination",
      })
    ).toBeInTheDocument();

    expect(loginMock).toHaveBeenCalledWith(
      "test@example.com",
      "DummyPassword123",
      "123456"
    );
  });

  it("does not submit an invalid authenticator code", async () => {
    const user = userEvent.setup();

    renderLogin();

    await enterCredentials(user);

    const code = screen.getByLabelText(
      "Authenticator code"
    );

    await user.type(code, "123");

    await submitLogin(user);

    expect(code).toBeInvalid();
    expect(loginMock).not.toHaveBeenCalled();
  });

  it("does not directly transmit or persist credentials", async () => {
    const user = userEvent.setup();

    const fetchSpy = vi.spyOn(
      globalThis,
      "fetch"
    ).mockRejectedValue(
      new Error("Unexpected network request")
    );

    const storageSpy = vi.spyOn(
      Storage.prototype,
      "setItem"
    );

    renderLogin();

    await enterCredentials(user);
    await submitLogin(user);

    expect(
      await screen.findByRole("status")
    ).toHaveTextContent("Sign in failed.");

    expect(loginMock).toHaveBeenCalledTimes(1);
    expect(fetchSpy).not.toHaveBeenCalled();
    expect(storageSpy).not.toHaveBeenCalled();
  });
});
