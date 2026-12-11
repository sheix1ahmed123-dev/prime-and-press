import "dotenv/config";
import { defineConfig } from "prisma/config";

const validationDatabaseUrl =
    process.env.PRISMA_VALIDATION_DATABASE_URL;

if (!validationDatabaseUrl) {
    throw new Error(
        "PRISMA_VALIDATION_DATABASE_URL is required."
    );
}

const databaseUrl = new URL(validationDatabaseUrl);

if (
    databaseUrl.protocol !== "postgresql:" ||
    databaseUrl.hostname !== "127.0.0.1" ||
    databaseUrl.port !== "5432" ||
    databaseUrl.pathname !== "/prime_and_press_validation"
) {
    throw new Error(
        "Prisma is restricted to the isolated validation database."
    );
}

if (databaseUrl.search || databaseUrl.hash) {
    throw new Error(
        "Unexpected validation database URL parameters."
    );
}

export default defineConfig({
    schema: "prisma/schema.prisma",
    migrations: {
        path: "prisma/migrations",
    },
    datasource: {
        url: validationDatabaseUrl,
    },
});
