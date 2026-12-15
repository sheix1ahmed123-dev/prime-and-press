import { describe, expect, it } from "vitest";

import {
    parseMinor,
    calculatePercentage,
    calculatePayroll,
    calculateOvertime,
    calculateAttendance,
    calculateLeaveBalance
} from "../src/modules/workforce/workforce-calculations.js";

import {
    workforceCapabilities,
    matchesEmployeeOwnership
} from "../src/modules/workforce/workforce-policy.js";

describe("Phase 7 exact monetary arithmetic", () => {
    it.each([
        ["0", 0n],
        ["1", 1n],
        ["9223372036854775807", 9223372036854775807n]
    ])("parses exact minor units %s", (input, expected) => {
        expect(parseMinor(input)).toBe(expected);
    });

    it.each([
        "-1", "1.5", "1e5", "NaN", "",
        "01", "9223372036854775808"
    ])("rejects invalid money %s", input => {
        expect(() => parseMinor(input)).toThrow();
    });

    it("calculates gross and net salary", () => {
        expect(
            calculatePayroll("5000000", ["500000"], ["250000"])
        ).toEqual({
            baseMinor: "5000000",
            grossMinor: "5500000",
            deductionMinor: "250000",
            netMinor: "5250000"
        });
    });

    it("rejects negative net salary", () => {
        expect(() =>
            calculatePayroll("100", [], ["101"])
        ).toThrow();
    });

    it("rejects gross salary overflow", () => {
        expect(() =>
            calculatePayroll("9223372036854775807", ["1"], [])
        ).toThrow();
    });

    it("rounds percentages half up", () => {
        expect(calculatePercentage("105", "10")).toBe("11");
    });

    it("supports exact decimal percentages", () => {
        expect(calculatePercentage("100000", "12.345678"))
            .toBe("12346");
    });

    it("rejects percentage above 100", () => {
        expect(() => calculatePercentage("100", "101")).toThrow();
    });

    it("calculates approved overtime", () => {
        expect(calculateOvertime("60000", 90, "1.5"))
            .toBe("135000");
    });

    it("rejects invalid overtime duration", () => {
        expect(() => calculateOvertime("100", -1, "1.5"))
            .toThrow();
    });

    it("rejects fractional attendance minutes", () => {
        expect(() => calculateOvertime("100", 1.5, "1.5"))
            .toThrow();
    });
});

describe("Phase 7 attendance calculations", () => {
    const attendance = {
        startsAt: "2026-12-14T20:00:00Z",
        endsAt: "2026-12-15T04:00:00Z"
    };

    it("supports overnight attendance", () => {
        expect(calculateAttendance(attendance, [])).toEqual({
            elapsedMinutes: 480,
            breakMinutes: 0,
            workedMinutes: 480
        });
    });

    it("deducts valid breaks", () => {
        expect(calculateAttendance(attendance, [{
            startsAt: "2026-12-15T00:00:00Z",
            endsAt: "2026-12-15T00:30:00Z"
        }])).toEqual({
            elapsedMinutes: 480,
            breakMinutes: 30,
            workedMinutes: 450
        });
    });

    it("rejects overlapping breaks", () => {
        expect(() => calculateAttendance(attendance, [
            {
                startsAt: "2026-12-15T00:00:00Z",
                endsAt: "2026-12-15T00:30:00Z"
            },
            {
                startsAt: "2026-12-15T00:15:00Z",
                endsAt: "2026-12-15T00:45:00Z"
            }
        ])).toThrow();
    });

    it("rejects breaks outside attendance", () => {
        expect(() => calculateAttendance(attendance, [{
            startsAt: "2026-12-14T19:00:00Z",
            endsAt: "2026-12-14T19:30:00Z"
        }])).toThrow();
    });

    it("rejects reversed attendance", () => {
        expect(() => calculateAttendance({
            startsAt: attendance.endsAt,
            endsAt: attendance.startsAt
        }, [])).toThrow();
    });

    it("rejects invalid calendar dates", () => {
        expect(() => calculateAttendance({
            startsAt: "2026-02-30T10:00:00Z",
            endsAt: "2026-03-02T12:00:00Z"
        }, [])).toThrow();
    });

    it("rejects timezone-ambiguous input", () => {
        expect(() => calculateAttendance({
            startsAt: "2026-12-14T20:00:00",
            endsAt: attendance.endsAt
        }, [])).toThrow();
    });
});

describe("Phase 7 leave calculations", () => {
    it("calculates leave balance", () => {
        expect(calculateLeaveBalance(4800, [-480, 120]))
            .toBe(4440);
    });

    it("rejects insufficient balance", () => {
        expect(() => calculateLeaveBalance(100, [-101]))
            .toThrow();
    });

    it("rejects fractional leave", () => {
        expect(() => calculateLeaveBalance(100, [-0.5]))
            .toThrow();
    });
});

describe("Phase 7 security policy", () => {
    const session = {
        companyId: "company-a",
        userId: "user-a"
    };

    const employee = {
        companyId: "company-a",
        userId: "user-a",
        employmentStatus: "ACTIVE"
    };

    it("keeps all unverified capabilities disabled", () => {
        expect(Object.values(workforceCapabilities))
            .not.toContain(true);
    });

    it("matches active employee ownership", () => {
        expect(matchesEmployeeOwnership(session, employee))
            .toBe(true);
    });

    it("rejects cross-company ownership", () => {
        expect(matchesEmployeeOwnership(session, {
            ...employee,
            companyId: "company-b"
        })).toBe(false);
    });

    it("rejects another employee", () => {
        expect(matchesEmployeeOwnership(session, {
            ...employee,
            userId: "user-b"
        })).toBe(false);
    });

    it("rejects terminated employee", () => {
        expect(matchesEmployeeOwnership(session, {
            ...employee,
            employmentStatus: "TERMINATED"
        })).toBe(false);
    });

    it("rejects employee without identity mapping", () => {
        expect(matchesEmployeeOwnership(session, {
            ...employee,
            userId: null
        })).toBe(false);
    });
});
