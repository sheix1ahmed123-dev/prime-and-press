export function aggregateKitchenStatus(
  statuses: readonly string[],
): "CONFIRMED" | "IN_PROGRESS" | "READY" | "SERVED" {
  if (!statuses.length) {
    throw new Error("Kitchen tickets required");
  }

  const allowed = new Set([
    "QUEUED", "PREPARING", "READY", "SERVED",
  ]);

  if (statuses.some(status => !allowed.has(status))) {
    throw new Error("Unsupported kitchen state");
  }

  if (statuses.every(status => status === "SERVED")) {
    return "SERVED";
  }

  if (statuses.every(status =>
    status === "READY" || status === "SERVED"
  )) {
    return "READY";
  }

  if (statuses.every(status => status === "QUEUED")) {
    return "CONFIRMED";
  }

  return "IN_PROGRESS";
}