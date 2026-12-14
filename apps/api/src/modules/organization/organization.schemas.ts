import { z } from "zod";

const name = z.string().trim().min(1).max(150);

const code = z.string()
  .trim()
  .regex(/^[A-Z0-9_-]{2,32}$/);

const countryCode = z.string().regex(/^[A-Z]{2}$/);
const currencyCode = z.string().regex(/^[A-Z]{3}$/);

const timezone = z.string().min(1).max(100).refine((value) => {
  try {
    new Intl.DateTimeFormat("en", { timeZone: value });
    return true;
  } catch {
    return false;
  }
}, "Invalid timezone");

const cutoff = z.string().regex(
  /^(?:[01]\d|2[0-3]):[0-5]\d(?::[0-5]\d)?$/
);

export const companyUpdateSchema = z.object({
  name,
  legalName: z.string().trim().min(1).max(200).nullable(),
  version: z.number().int().positive()
}).strict();

export const brandCreateSchema = z.object({
  name,
  code
}).strict();

export const brandUpdateSchema = z.object({
  name,
  version: z.number().int().positive()
}).strict();

export const branchCreateSchema = z.object({
  brandId: z.string().uuid(),
  name,
  code,
  address: z.string().trim().max(1000).nullable(),
  city: z.string().trim().max(100).nullable(),
  countryCode,
  currencyCode,
  timezone,
  businessDayCutoff: cutoff
}).strict();

export const branchUpdateSchema = z.object({
  name,
  address: z.string().trim().max(1000).nullable(),
  city: z.string().trim().max(100).nullable(),
  timezone,
  businessDayCutoff: cutoff,
  version: z.number().int().positive()
}).strict();

export const paginationSchema = z.object({
  limit: z.coerce.number().int().min(1).max(100).default(25),
  offset: z.coerce.number().int().min(0).max(10000).default(0)
}).strict();

export const organizationIdSchema = z.string().uuid();

export const statusUpdateSchema = z.object({
  status: z.enum(["ACTIVE", "INACTIVE"]),
  version: z.number().int().positive()
}).strict();
