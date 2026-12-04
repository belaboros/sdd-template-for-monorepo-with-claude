// js-ts quality gate (ADR-0006, ADR-0021). Complexity: warn above 10, fail above 15.
import js from "@eslint/js";
import tseslint from "typescript-eslint";
import sonarjs from "eslint-plugin-sonarjs";
import security from "eslint-plugin-security";

export default tseslint.config(
  { ignores: ["node_modules/**", "coverage/**", "**/dist/**", ".claude/**"] },
  js.configs.recommended,
  ...tseslint.configs.strictTypeChecked,
  sonarjs.configs.recommended,
  security.configs.recommended,
  {
    languageOptions: {
      parserOptions: {
        projectService: { allowDefaultProject: ["*.mjs", "*.cjs", "*.ts"] },
        tsconfigRootDir: import.meta.dirname,
      },
    },
    rules: {
      complexity: ["error", 15],
      "sonarjs/cyclomatic-complexity": ["warn", { threshold: 10 }],
      "sonarjs/cognitive-complexity": ["error", 15],
      "max-depth": ["error", 4],
      "max-params": ["error", 5],
      "max-lines-per-function": ["warn", 80],
    },
  },
  {
    files: ["**/*.cjs"],
    languageOptions: {
      sourceType: "commonjs",
      globals: { require: "readonly", module: "writable", process: "readonly" },
    },
    rules: { "@typescript-eslint/no-require-imports": "off" },
  },
  {
    files: ["**/*.{cjs,mjs}", "*.config.ts"],
    ...tseslint.configs.disableTypeChecked,
  },
  {
    // eslint-plugin-security's preset only warns, and warnings do not fail the gate (ADR-0021).
    files: ["{apps,libs}/**/*.{ts,tsx,js,mjs,cjs}"],
    rules: Object.fromEntries(
      Object.keys(security.configs.recommended.rules).map((r) => [r, "error"]),
    ),
  },
);
