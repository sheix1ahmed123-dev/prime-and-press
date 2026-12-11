import { spawnSync } from "node:child_process";
import { readFileSync, existsSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const require = createRequire(import.meta.url);

const apiRoot = fileURLToPath(
    new URL("../", import.meta.url)
);

const prismaPackagePath = require.resolve(
    "prisma/package.json"
);

const prismaPackage = JSON.parse(
    readFileSync(prismaPackagePath, "utf8")
);

if (prismaPackage.version !== "7.10.1") {
    throw new Error("Unexpected Prisma CLI version.");
}

const binPath =
    typeof prismaPackage.bin === "string"
        ? prismaPackage.bin
        : prismaPackage.bin?.prisma;

if (!binPath) {
    throw new Error("Prisma CLI entry point missing.");
}

const prismaCli = resolve(
    dirname(prismaPackagePath),
    binPath
);

if (!existsSync(prismaCli)) {
    throw new Error("Local Prisma CLI not found.");
}

const childEnvironment = {
    ...process.env,
    PRISMA_VALIDATION_DATABASE_URL:
        "postgresql://validation_placeholder:placeholder@127.0.0.1:5432/prime_and_press_validation",
};

delete childEnvironment.PGPASSWORD;

const result = spawnSync(
    process.execPath,
    [prismaCli, "generate"],
    {
        cwd: apiRoot,
        env: childEnvironment,
        stdio: "inherit",
        shell: false,
    }
);

if (result.error) {
    throw result.error;
}

if (result.status !== 0) {
    console.error("Prisma Client generation failed.");
    process.exitCode = result.status ?? 1;
} else {
    console.log("Reproducible Prisma generation: PASS");
}
