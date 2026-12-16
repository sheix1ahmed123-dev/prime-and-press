export function RecordStatus({ value }: { value: string }) {
  const normalized = value.trim().toUpperCase().replaceAll(" ", "_");
  const positive = ["ACTIVE", "ENABLED", "VERIFIED", "CONFIRMED", "COMPLETED", "PAID", "SERVED", "READY", "APPROVED", "PUBLISHED", "SUCCESS", "OPEN"];
  const warning = ["PENDING", "PARTIAL", "PREPARING", "IN_PROGRESS", "INVITED", "DRAFT", "QUEUED", "UNPAID", "NOT_VERIFIED"];
  const negative = ["FAILED", "REJECTED", "CANCELLED", "EXPIRED", "ERROR", "BLOCKED"];
  const tone = positive.includes(normalized) ? "positive" : warning.includes(normalized) ? "warning" : negative.includes(normalized) ? "danger" : "neutral";

  return (
    <span className={"pp-status pp-status-" + tone}>
      {value.replaceAll("_", " ") || "Unknown"}
    </span>
  );
}

export function RecordCell({ column, value }: { column: string; value: string }) {
  if (/(^|_)status$/.test(column) && value !== "-") {
    return <RecordStatus value={value} />;
  }

  return <>{value}</>;
}
