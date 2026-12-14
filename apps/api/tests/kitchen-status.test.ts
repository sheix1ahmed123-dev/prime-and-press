import { describe, expect, it } from "vitest";
import {
  aggregateKitchenStatus,
} from "../src/modules/selling/kitchen-status.js";

describe("Multi-station order aggregation", () => {
  it.each([
    [["QUEUED"], "CONFIRMED"],
    [["QUEUED","QUEUED"], "CONFIRMED"],
    [["PREPARING"], "IN_PROGRESS"],
    [["QUEUED","PREPARING"], "IN_PROGRESS"],
    [["READY","QUEUED"], "IN_PROGRESS"],
    [["READY","PREPARING"], "IN_PROGRESS"],
    [["SERVED","QUEUED"], "IN_PROGRESS"],
    [["SERVED","PREPARING"], "IN_PROGRESS"],
    [["READY"], "READY"],
    [["READY","READY"], "READY"],
    [["READY","SERVED"], "READY"],
    [["SERVED","READY"], "READY"],
    [["SERVED"], "SERVED"],
    [["SERVED","SERVED"], "SERVED"],
  ] as const)(
    "aggregates %j to %s",
    (statuses, expected) => {
      expect(aggregateKitchenStatus(statuses))
        .toBe(expected);
    },
  );

  it("rejects empty tickets", () => {
    expect(() => aggregateKitchenStatus([]))
      .toThrow();
  });

  it("rejects unsupported cancellation", () => {
    expect(() =>
      aggregateKitchenStatus(["CANCELLED","READY"])
    ).toThrow();
  });

  it("rejects unknown state", () => {
    expect(() =>
      aggregateKitchenStatus(["PAID"])
    ).toThrow();
  });
});