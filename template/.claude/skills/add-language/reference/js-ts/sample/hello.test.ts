import { expect, it, vi } from "vitest";
import { main } from "./hello.js";

it("prints Hello world! to standard output", () => {
  const log = vi.spyOn(console, "log").mockImplementation(() => undefined);
  main();
  expect(log).toHaveBeenCalledWith("Hello world!");
  log.mockRestore();
});
