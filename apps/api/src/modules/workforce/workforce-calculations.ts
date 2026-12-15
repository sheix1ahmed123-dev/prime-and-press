const MAX_MINOR = 9223372036854775807n;

function checkedMoney(value: bigint): bigint {
    if (value < 0n || value > MAX_MINOR) {
        throw new RangeError("Money outside supported range");
    }
    return value;
}

export function parseMinor(value: string): bigint {
    if (!/^(0|[1-9]\d{0,18})$/.test(value)) {
        throw new RangeError("Invalid monetary amount");
    }
    return checkedMoney(BigInt(value));
}

function parseRate(value: string): bigint {
    if (!/^(0|[1-9]\d{0,13})(\.\d{1,6})?$/.test(value)) {
        throw new RangeError("Invalid exact decimal rate");
    }

    const [whole = "0", fraction = ""] = value.split(".");

    return BigInt(whole) * 1000000n +
        BigInt(fraction.padEnd(6, "0"));
}

function roundHalfUp(
    numerator: bigint,
    denominator: bigint
): bigint {
    if (numerator < 0n || denominator <= 0n) {
        throw new RangeError("Invalid rounding operands");
    }

    return (numerator + denominator / 2n) / denominator;
}

export function calculatePercentage(
    amountMinor: string,
    percentage: string
): string {
    const rate = parseRate(percentage);

    if (rate > 100000000n) {
        throw new RangeError("Percentage exceeds 100");
    }

    return checkedMoney(
        roundHalfUp(
            parseMinor(amountMinor) * rate,
            100000000n
        )
    ).toString();
}

export function calculatePayroll(
    baseMinor: string,
    earnings: readonly string[],
    deductions: readonly string[]
) {
    if (earnings.length > 100 || deductions.length > 100) {
        throw new RangeError("Too many payroll components");
    }

    const base = parseMinor(baseMinor);

    const gross = checkedMoney(
        earnings.reduce(
            (sum, value) => sum + parseMinor(value),
            base
        )
    );

    const totalDeductions = checkedMoney(
        deductions.reduce(
            (sum, value) => sum + parseMinor(value),
            0n
        )
    );

    if (totalDeductions > gross) {
        throw new RangeError("Negative net salary is not permitted");
    }

    return {
        baseMinor: base.toString(),
        grossMinor: gross.toString(),
        deductionMinor: totalDeductions.toString(),
        netMinor: (gross - totalDeductions).toString()
    };
}

function validateMinutes(value: number): void {
    if (
        !Number.isSafeInteger(value) ||
        value < 0 ||
        value > 44640
    ) {
        throw new RangeError("Invalid duration");
    }
}

export function calculateOvertime(
    hourlyRateMinor: string,
    approvedMinutes: number,
    multiplier: string
): string {
    validateMinutes(approvedMinutes);

    const rate = parseMinor(hourlyRateMinor);
    const factor = parseRate(multiplier);

    return checkedMoney(
        roundHalfUp(
            rate * BigInt(approvedMinutes) * factor,
            60000000n
        )
    ).toString();
}

type Interval = {
    startsAt: string;
    endsAt: string;
};

function timestamp(value: string): number {
    if (!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{3})?Z$/.test(value)) {
        throw new RangeError("Explicit UTC timestamp required");
    }

    const result = Date.parse(value);

    if (!Number.isFinite(result)) {
        throw new RangeError("Invalid timestamp");
    }

    const normalized = value.includes(".")
        ? value
        : value.replace("Z", ".000Z");

    if (new Date(result).toISOString() !== normalized) {
        throw new RangeError("Invalid calendar timestamp");
    }

    return result;
}

export function calculateAttendance(
    attendance: Interval,
    breaks: readonly Interval[]
) {
    if (breaks.length > 50) {
        throw new RangeError("Too many breaks");
    }

    const start = timestamp(attendance.startsAt);
    const end = timestamp(attendance.endsAt);

    if (end <= start || end - start > 86400000) {
        throw new RangeError("Invalid attendance interval");
    }

    const sorted = breaks.map(item => ({
        start: timestamp(item.startsAt),
        end: timestamp(item.endsAt)
    })).sort((a, b) => a.start - b.start);

    let lastEnd = start;
    let breakMs = 0;

    for (const item of sorted) {
        if (
            item.start < start ||
            item.end > end ||
            item.end <= item.start ||
            item.start < lastEnd
        ) {
            throw new RangeError("Invalid or overlapping break");
        }

        breakMs += item.end - item.start;
        lastEnd = item.end;
    }

    const elapsedMs = end - start;
    const workedMs = elapsedMs - breakMs;

    return {
        elapsedMinutes: Math.floor(elapsedMs / 60000),
        breakMinutes: Math.floor(breakMs / 60000),
        workedMinutes: Math.floor(workedMs / 60000)
    };
}

export function calculateLeaveBalance(
    openingMinutes: number,
    adjustments: readonly number[]
): number {
    validateMinutes(openingMinutes);

    if (adjustments.length > 1000) {
        throw new RangeError("Too many leave adjustments");
    }

    let balance = openingMinutes;

    for (const adjustment of adjustments) {
        validateMinutes(Math.abs(adjustment));

        balance += adjustment;

        if (!Number.isSafeInteger(balance) || balance < 0) {
            throw new RangeError("Insufficient leave balance");
        }
    }

    return balance;
}
