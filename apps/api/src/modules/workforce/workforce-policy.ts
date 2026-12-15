export const workforceCapabilities = Object.freeze({
    employeeDirectory: false,
    privateDocuments: false,
    compensation: false,
    payrollRuns: false,
    employeeSelfService: false,
    attendanceWrites: false,
    leaveApproval: false,
    assessmentScoring: false,
    payrollPosting: false,
    salaryDisbursement: false,
    biometricIntegration: false
} as const);

export type WorkforceCapability =
    keyof typeof workforceCapabilities;

export function isWorkforceCapabilityEnabled(
    capability: WorkforceCapability
): boolean {
    return Boolean(workforceCapabilities[capability]);
}

export function matchesEmployeeOwnership(
    authenticated: {
        companyId: string;
        userId: string;
    },
    employee: {
        companyId: string;
        userId: string | null;
        employmentStatus: string;
    }
): boolean {
    return Boolean(
        authenticated.companyId &&
        authenticated.userId &&
        employee.userId &&
        authenticated.companyId === employee.companyId &&
        authenticated.userId === employee.userId &&
        employee.employmentStatus === "ACTIVE"
    );
}
