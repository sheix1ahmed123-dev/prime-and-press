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

import {
  Button,
  Input,
  Card,
  StatusBadge,
} from "../src/components/ui";

describe("Shared UI components", () => {
  it("renders an accessible button", () => {
    render(<Button>Save order</Button>);

    expect(
      screen.getByRole("button", { name: "Save order" })
    ).toBeEnabled();
  });

  it("handles button clicks", async () => {
    const user = userEvent.setup();
    const handler = vi.fn();

    render(
      <Button onClick={handler}>
        Save order
      </Button>
    );

    await user.click(
      screen.getByRole("button", { name: "Save order" })
    );

    expect(handler).toHaveBeenCalledTimes(1);
  });

  it("prevents clicks on disabled buttons", async () => {
    const user = userEvent.setup();
    const handler = vi.fn();

    render(
      <Button disabled onClick={handler}>
        Submit payment
      </Button>
    );

    await user.click(
      screen.getByRole("button", {
        name: "Submit payment",
      })
    );

    expect(handler).not.toHaveBeenCalled();
  });

  it("associates input labels with their fields", () => {
    render(<Input label="Branch name" />);

    expect(
      screen.getByLabelText("Branch name")
    ).toBeInTheDocument();
  });

  it("exposes input validation errors", () => {
    render(
      <Input
        label="Branch name"
        error="Branch name is required."
      />
    );

    expect(
      screen.getByLabelText("Branch name")
    ).toHaveAttribute("aria-invalid", "true");

    expect(
      screen.getByRole("alert")
    ).toHaveTextContent("Branch name is required.");
  });

  it("renders card content", () => {
    render(<Card>Restaurant overview</Card>);

    expect(
      screen.getByText("Restaurant overview")
    ).toBeInTheDocument();
  });

  it("renders operational status text", () => {
    render(
      <StatusBadge variant="success">
        Completed
      </StatusBadge>
    );

    expect(
      screen.getByText("Completed")
    ).toBeInTheDocument();
  });
});
