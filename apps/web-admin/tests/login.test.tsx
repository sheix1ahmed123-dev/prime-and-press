import {
  describe,
  expect,
  it,
  vi,
} from "vitest";

import {
  render,
  screen,
} from "@testing-library/react";

import userEvent from "@testing-library/user-event";

import { LoginPage } from "../src/pages/LoginPage";

describe("Prime & Press login", () => {
  it("renders the product branding", () => {
    render(<LoginPage />);

    expect(
      screen.getByRole("heading", {
        name: "Prime & Press",
      })
    ).toBeInTheDocument();
  });

  it("renders the email and password fields", () => {
    render(<LoginPage />);

    expect(
      screen.getByLabelText("Email address")
    ).toBeInTheDocument();

    expect(
      screen.getByLabelText("Password", { exact: true })
    ).toBeInTheDocument();
  });

  it("requires both credentials", () => {
    render(<LoginPage />);

    expect(
      screen.getByLabelText("Email address")
    ).toBeRequired();

    expect(
      screen.getByLabelText("Password", { exact: true })
    ).toBeRequired();
  });

  it("hides the password by default", () => {
    render(<LoginPage />);

    expect(
      screen.getByLabelText("Password", { exact: true })
    ).toHaveAttribute("type", "password");
  });

  it("supports password visibility toggling", async () => {
    const user = userEvent.setup();

    render(<LoginPage />);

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

    render(<LoginPage />);

    const email = screen.getByLabelText("Email address");

    await user.type(email, "invalid-email");

    expect(email).toBeInvalid();
  });

  it("does not grant access before authentication exists", async () => {
    const user = userEvent.setup();

    render(<LoginPage />);

    await user.type(
      screen.getByLabelText("Email address"),
      "test@example.com"
    );

    await user.type(
      screen.getByLabelText("Password", { exact: true }),
      "DummyPassword123"
    );

    await user.click(
      screen.getByRole("button", { name: "Sign in" })
    );

    expect(
      screen.getByRole("status")
    ).toHaveTextContent("Authentication is not available yet");

    expect(
      screen.getByRole("button", { name: "Sign in" })
    ).toBeInTheDocument();
  });

  it("does not send or store credentials during setup", async () => {
    const user = userEvent.setup();

    const fetchSpy = vi.spyOn(globalThis, "fetch");

    const storageSpy = vi.spyOn(
      Storage.prototype,
      "setItem"
    );

    render(<LoginPage />);

    await user.type(
      screen.getByLabelText("Email address"),
      "test@example.com"
    );

    await user.type(
      screen.getByLabelText("Password", { exact: true }),
      "DummyPassword123"
    );

    await user.click(
      screen.getByRole("button", { name: "Sign in" })
    );

    expect(fetchSpy).not.toHaveBeenCalled();
    expect(storageSpy).not.toHaveBeenCalled();
  });
});
