import { defineConfig } from "vitest/config";

export default defineConfig({
  test: {
    include: [
      "{apps,libs}/*/{src,tests}/**/*.test.ts",
      "tools/quality/js-ts/sample/*.test.ts",
    ],
    coverage: {
      provider: "v8",
      include: ["{apps,libs}/*/src/**/*.ts", "tools/quality/js-ts/sample/*.ts"],
      exclude: ["**/*.test.ts"],
      thresholds: { lines: 80 },
    },
  },
});
